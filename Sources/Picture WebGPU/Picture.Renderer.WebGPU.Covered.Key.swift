#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered {
        /// What the coverage of a shape's paints follows from, whatever the paints are: the path, the fill's rule
        /// and the stroke's pen, the transform, and the reach of raster space. Two shapes with equal keys cover the
        /// same pixels, so the second takes what was worked out for the first.
        ///
        /// A key holds the transform and the reach, and of the path, the rule and the pen two hashes made apart,
        /// 128 bits together: comparing two keys never walks a path, which every shape of every frame would pay
        /// for. Two different paths with both hashes equal are taken for one; the hashes are seeded anew for each
        /// run of the program.
        struct Key: Hashable {
            let transform: Picture.Transform
            let reach: Picture.Renderer.CPU.Box
            let first: Int
            let second: Int

            init(_ shape: Picture.Shape, _ transform: Picture.Transform, _ reach: Picture.Renderer.CPU.Box) {
                self.transform = transform
                self.reach = reach
                var one = Hasher()
                var other = Hasher()
                other.combine(1)
                for index in 0..<2 {
                    index == 0 ? one.combine(shape.path) : other.combine(shape.path)
                    index == 0 ? one.combine(shape.fill?.rule) : other.combine(shape.fill?.rule)
                    index == 0 ? one.combine(shape.stroke?.pen) : other.combine(shape.stroke?.pen)
                }
                first = one.finalize()
                second = other.finalize()
            }

            static func == (first: Self, second: Self) -> Bool {
                first.first == second.first && first.second == second.second && first.reach == second.reach && first.transform == second.transform
            }

            func hash(into hasher: inout Hasher) {
                hasher.combine(first)
            }
        }
    }
#endif
