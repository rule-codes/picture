#if CPU
    package import Picture

    extension Picture.Renderer {
        package struct Lattice {
            package let origin: SIMD4<UInt32>
            package let size: SIMD4<Int32>
            package let count: Int
        }
    }

    extension Picture.Renderer.Lattice {
        package static let points = 174_762 * 6

        package init(_ box: Picture.Renderer.CPU.Box, back: (across: SIMD4<Float>, down: SIMD4<Float>), frequency: Double, phase: Double) {
            let xs = [Double(box.left) + 0.5, Double(box.right) - 0.5]
            let ys = [Double(box.top) + 0.5, Double(box.bottom) - 0.5]
            var low = (x: Double.infinity, y: Double.infinity)
            var high = (x: -Double.infinity, y: -Double.infinity)
            for x in xs {
                for y in ys {
                    let px = (Double(back.across.x) * x + Double(back.across.y) * y + Double(back.across.z)) * frequency
                    let py = (Double(back.down.x) * x + Double(back.down.y) * y + Double(back.down.z)) * frequency
                    low = (Swift.min(low.x, px), Swift.min(low.y, py))
                    high = (Swift.max(high.x, px), Swift.max(high.y, py))
                }
            }
            let z = Double(Float(phase))
            guard box.area > 0, let across = Self.cells(from: low.x, through: high.x), let down = Self.cells(from: low.y, through: high.y),
                let deep = Self.cells(from: z, through: z), Double(across.count) * Double(down.count) * Double(deep.count) <= Double(Self.points)
            else {
                self.init(origin: .zero, size: .zero, count: 0)
                return
            }
            let size = SIMD4(Int32(clamping: across.count), Int32(clamping: down.count), Int32(clamping: deep.count), 0)
            self.init(
                origin: SIMD4(UInt32(truncatingIfNeeded: across.first), UInt32(truncatingIfNeeded: down.first), UInt32(truncatingIfNeeded: deep.first), 0),
                size: size,
                count: Int(size.x) &* Int(size.y) &* Int(size.z)
            )
        }

        static func cells(from low: Double, through high: Double) -> (first: Int64, count: Int64)? {
            guard low.magnitude < 0x1p40, high.magnitude < 0x1p40, let first = Int64(exactly: low.rounded(.down)), let last = Int64(exactly: high.rounded(.down))
            else { return nil }
            return (first &- 2, last &- first &+ 6)
        }
    }
#endif
