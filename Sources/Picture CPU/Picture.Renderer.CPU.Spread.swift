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
            Picture.Pixel(color: .init(red: lanes[0], green: lanes[1], blue: lanes[2]), alpha: lanes[3])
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
                let first = -(kernel.weights.count / 2)
                let heaviest = Double(kernel.weights.reduce(0, Swift.max))
                return Self.chained(
                    kernel.weights.enumerated().map { tap in
                        (Int32(first + tap.offset), Double(tap.element) >= heaviest * Self.faintest ? Double(tap.element) : 0)
                    }
                )

            case .boxes(let cascade):
                guard Int(bitPattern: cascade.count) > 0 else { return nil }
                return Self.chained(Self.taps(cascade))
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
            if offsets.isEmpty, !taps.isEmpty {
                return ([taps[taps.count / 2].offset], [1])
            }
            return (offsets, parameters)
        }

        package static func taps(_ cascade: Raster<SIMD4<Float>>.Cascade<Float>) -> [(offset: Int32, weight: Double)] {
            let radius = Int(bitPattern: cascade.radius)
            let end = Double(cascade.end)
            let scale = 1 / (Double(2 * radius + 1) + 2 * end)
            var box = [Double](repeating: scale, count: 2 * radius + 3)
            box[0] = end * scale
            box[box.index(before: box.endIndex)] = end * scale
            var kernel: [Double] = [1]
            for _ in 0..<Int(bitPattern: cascade.count) {
                var next = [Double](repeating: 0, count: kernel.count + box.count - 1)
                for (i, a) in kernel.enumerated() {
                    for (j, b) in box.enumerated() { next[i + j] += a * b }
                }
                kernel = next
            }
            let reach = Int(bitPattern: cascade.reach)
            return kernel.enumerated().map { (Int32($0.offset - reach), $0.element) }
        }
    }
#endif
