#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered {
        struct Key: Hashable {
            let transform: Picture.Transform
            let reach: Picture.Renderer.CPU.Box
            let first: Int
            let second: Int

            init(_ shape: Picture.Shape, _ transform: Picture.Transform, _ reach: Picture.Renderer.CPU.Box) {
                self.transform = transform
                self.reach = reach
                first = Drawn(shape, seed: 0).hashValue
                second = Drawn(shape, seed: 1).hashValue
            }
        }
    }

    extension Picture.Renderer.WebGPU.Covered.Key {
        static func == (first: Self, second: Self) -> Bool {
            first.first == second.first && first.second == second.second && first.reach == second.reach && first.transform == second.transform
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(first)
        }
    }
#endif
