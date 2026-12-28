#if CPU
    import Picture
    import Standard_Library_Extensions

    extension Picture.Renderer.CPU.Canvas {
        struct Samples<Value> {
            let columns: Int
            let values: [Value]
        }
    }

    extension Picture.Renderer.CPU.Canvas.Samples {
        init(_ values: [Value], over tile: Picture.Renderer.CPU.Box) {
            self.init(columns: tile.width &* Picture.Renderer.CPU.samples, values: values)
        }

        @inline(__always)
        subscript(row: Int, column: Int) -> Value? {
            values.element(at: row &* columns &+ column)
        }
    }
#endif
