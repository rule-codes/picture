#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// How a blur spreads a sheet along one axis: the Gaussian kernel itself below a deviation of
        /// `Spread.threshold` pixels, and from there on a cascade of boxes whose cost does not grow with the deviation.
        package enum Spread {
            case exact(Raster<Picture.Pixel>.Kernel<Float>)
            case boxes(Raster<SIMD4<Float>>.Cascade<Float>)
        }
    }

    extension Picture.Renderer.CPU.Spread {
        /// The deviation in pixels from which a blur is a cascade of boxes.
        static let threshold: Double = 2

        /// The passes of the cascade.
        static let passes: Cardinal = 5

        /// The spread of a Gaussian of a deviation in pixels, or nil for a deviation that is negative or not finite.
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

        /// How far the spread reads beyond a pixel on each side.
        package var reach: Int {
            switch self {
            case .exact(let kernel): Int(clamping: kernel.radius)
            case .boxes(let cascade): Int(clamping: cascade.reach)
            }
        }

        /// The pixels as four lanes, red, green, blue and alpha.
        static func lanes(_ pixel: Picture.Pixel) -> SIMD4<Float> {
            SIMD4(pixel.color.red, pixel.color.green, pixel.color.blue, pixel.alpha)
        }

        /// Four lanes as a pixel.
        static func pixel(_ lanes: SIMD4<Float>) -> Picture.Pixel {
            Picture.Pixel(color: .init(red: lanes[0], green: lanes[1], blue: lanes[2]), alpha: lanes[3])
        }

        /// A raster spread across by one spread and down by another, transparent beyond its edge.
        static func applied(
            _ across: Self,
            _ down: Self,
            to raster: Raster<Picture.Pixel>
        ) -> Raster<Picture.Pixel> {
            down.spread(across.spread(raster, down: false), down: true)
        }

        /// A raster spread along one axis.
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
        /// The taps a GPU renderer's chain kernel reads to spread along an axis: the offsets of the taps with weight,
        /// and each weight over the sum of the weights up to it; nil for a cascade with no passes.
        package var taps: (offsets: [Int32], parameters: [Float])? {
            switch self {
            case .exact(let kernel):
                let first = -(kernel.weights.count / 2)
                let heaviest = Double(kernel.weights.max() ?? 0)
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

        /// Whether the spread leaves every pixel as it is, reading only its own.
        package var still: Bool {
            guard let taps else { return true }
            return taps.offsets == [0]
        }

        /// The least weight, as a share of a kernel's heaviest, a tap is read at: a lighter one moves no 8-bit level
        /// by more than a tenth, so a blur far narrower than a pixel reads only its middle tap and costs no pass.
        package static let faintest = 0x1p-12

        /// Taps of a kernel as the chain kernel reads them: the offsets of the taps with weight, and each weight over
        /// the sum of the weights up to it, so that the chain's running interpolation is the weighted mean. A kernel
        /// with no weight keeps its middle tap.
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

        /// A cascade of boxes as one kernel: the boxes, each `end` at its two outer taps and one at the rest, scaled
        /// to sum to one, convolved together, at the offsets the cascade reads from its reach. Spread per pixel
        /// with the chain kernel, every pixel is a thread of its own, where the cascade's running sum along a row
        /// is one thread per row.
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
