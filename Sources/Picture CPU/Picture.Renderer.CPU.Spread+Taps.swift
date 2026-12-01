#if CPU
    package import Picture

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
