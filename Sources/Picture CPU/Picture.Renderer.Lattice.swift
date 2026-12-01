#if CPU
    package import Picture

    extension Picture.Renderer {
        /// The lattice points a displacement's noise reads over a box of raster space, with two to spare on each
        /// side for rounding: the cells of the points the box's pixel centres map back to, scaled by the frequency,
        /// and the next point along each axis. A GPU renderer works the noise's gradients out at these points once
        /// for a layer, instead of eight times at every pixel. It has no points where the box or the map is not
        /// finite, or where they would be more than `points`: the noise then works each gradient out per pixel.
        package struct Lattice {
            package var origin: SIMD4<UInt32>
            package var size: SIMD4<Int32>
        }
    }

    extension Picture.Renderer.Lattice {
        /// The most lattice points a block of gradients holds.
        package static let points = 1 << 20

        /// How many points the lattice holds.
        package var count: Int { Int(size.x) * Int(size.y) * Int(size.z) }

        package init(_ box: Picture.Renderer.CPU.Box, back: (across: SIMD4<Float>, down: SIMD4<Float>), frequency: Double, phase: Double) {
            self.init(origin: .zero, size: .zero)
            guard box.area > 0 else { return }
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
            let bounds = [low.x, low.y, high.x, high.y, z]
            guard bounds.allSatisfy({ $0.isFinite && Swift.abs($0) < 0x1p40 }) else { return }
            let first = (x: Int64(low.x.rounded(.down)) - 2, y: Int64(low.y.rounded(.down)) - 2, z: Int64(z.rounded(.down)) - 2)
            let last = (x: Int64(high.x.rounded(.down)) + 3, y: Int64(high.y.rounded(.down)) + 3, z: Int64(z.rounded(.down)) + 3)
            let size = (x: last.x - first.x + 1, y: last.y - first.y + 1, z: last.z - first.z + 1)
            guard size.x * size.y * size.z <= Int64(Self.points) else { return }
            origin = SIMD4(UInt32(truncatingIfNeeded: first.x), UInt32(truncatingIfNeeded: first.y), UInt32(truncatingIfNeeded: first.z), 0)
            self.size = SIMD4(Int32(size.x), Int32(size.y), Int32(size.z), 0)
        }
    }
#endif
