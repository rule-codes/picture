#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        package enum Spread {
            case exact(Raster<Picture.Pixel>.Kernel<Float>)
            case boxes(Raster<SIMD4<Float>>.Cascade<Float>)
        }
    }

    extension Picture.Renderer.CPU.Spread {
        static let threshold: Double = 2

        static let passes: Cardinal = 5

        package init?(deviation: Double) {
            do throws(Raster<Picture.Pixel>.Kernel<Float>.Error) {
                if deviation < Self.threshold {
                    self = .exact(try .gaussian(deviation: Float(deviation)))
                    return
                }
            } catch {
                return nil
            }
            do throws(Raster<SIMD4<Float>>.Kernel<Float>.Error) {
                self = .boxes(try .gaussian(deviation: Float(deviation), count: Self.passes))
            } catch {
                return nil
            }
        }

        package var reach: Int {
            switch self {
            case .exact(let kernel): Int(clamping: kernel.radius)
            case .boxes(let cascade): Int(clamping: cascade.reach)
            }
        }

        static func lanes(_ pixel: Picture.Pixel) -> SIMD4<Float> {
            SIMD4(pixel.color.red, pixel.color.green, pixel.color.blue, pixel.alpha)
        }

        static func pixel(_ lanes: SIMD4<Float>) -> Picture.Pixel {
            Picture.Pixel(color: .init(red: lanes.x, green: lanes.y, blue: lanes.z), alpha: lanes.w)
        }

        static func applied(
            _ across: Self,
            _ down: Self,
            to raster: Raster<Picture.Pixel>
        ) -> Raster<Picture.Pixel> {
            down.spread(across.spread(raster, down: false), down: true)
        }

        func spread(_ raster: Raster<Picture.Pixel>, down: Bool) -> Raster<Picture.Pixel> {
            switch self {
            case .exact(let kernel):
                return raster.convolved(
                    horizontal: down ? .identity : kernel,
                    vertical: down ? kernel : .identity,
                    edge: .constant(.transparent)
                ) { from, to, parameter in
                    from.interpolated(to: to, at: parameter)
                }

            case .boxes(let cascade):
                return raster.map(Self.lanes)
                    .smoothed(horizontal: down ? .identity : cascade, vertical: down ? cascade : .identity, edge: .constant(.zero))
                    .map(Self.pixel)
            }
        }
    }

    extension Picture.Renderer.CPU.Spread {
        package var taps: (offsets: [Int32], parameters: [Float])? {
            switch self {
            case .exact(let kernel):
                let middle = kernel.weights.count / 2
                let heaviest = Double(kernel.weights.reduce(0, Swift.max))
                return Self.chained(
                    kernel.weights.enumerated().map { tap in
                        (Int32(clamping: tap.offset &- middle), Double(tap.element) >= heaviest * Self.faintest ? Double(tap.element) : 0)
                    }
                )

            case .boxes(let cascade):
                guard cascade.count > .zero, let taps = Self.taps(cascade) else { return nil }
                return Self.chained(taps)
            }
        }

        package var still: Bool {
            guard let taps else { return true }
            return taps.offsets == [0]
        }

        package static let faintest = 0x1p-12

        package static func chained(_ taps: [(offset: Int32, weight: Double)]) -> (offsets: [Int32], parameters: [Float]) {
            var offsets: [Int32] = []
            var parameters: [Float] = []
            var total: Double = 0
            for (offset, weight) in taps where weight > 0 {
                total += weight
                offsets.append(offset)
                parameters.append(Float(weight / total))
            }
            if offsets.isEmpty, let middle = taps.dropFirst(taps.count / 2).first {
                return ([middle.offset], [1])
            }
            return (offsets, parameters)
        }

        static func taps(_ cascade: Raster<SIMD4<Float>>.Cascade<Float>) -> [(offset: Int32, weight: Double)]? {
            do throws(Raster<SIMD4<Float>>.Kernel<Double>.Error) {
                let weights = try Raster<SIMD4<Float>>.Cascade<Double>(count: cascade.count, radius: cascade.radius, end: Double(cascade.end)).kernel.weights
                let middle = weights.count / 2
                return weights.enumerated().map { (Int32(clamping: $0.offset &- middle), $0.element) }
            } catch {
                return nil
            }
        }
    }
#endif
