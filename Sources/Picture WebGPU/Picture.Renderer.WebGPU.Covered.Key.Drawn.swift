#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered.Key {
        struct Drawn: Hashable {
            let seed: Int
            let path: Picture.Plane.Path
            let rule: Direction::Direction.Winding.Rule?
            let pen: Picture.Plane.Path.Stroke?

            init(_ shape: Picture.Shape, seed: Int) {
                self.seed = seed
                self.path = shape.path
                self.rule = shape.fill?.rule
                self.pen = shape.stroke?.pen
            }
        }
    }
#endif
