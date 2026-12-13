#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Drawing.Fallback {
        init?(_ effect: Picture.Effect) {
            switch effect {
            case .blur, .threshold, .grain, .displacement, .zoom, .chromatic, .kaleidoscope, .swirl: return nil
            case .pixelation: self = .pixelation
            }
        }

        init?(_ element: Picture.Element) {
            switch element {
            case .scene(let scene):
                guard Picture.Renderer.CPU.Staged.levels(scene).count > 4 else { return nil }
                self = .scene

            case .shape(let shape):
                if case .image(let image) = shape.fill?.paint, Picture.Renderer.Metal.Images.part(image) == nil {
                    self = .image
                    return
                }
                if case .image(let image) = shape.stroke?.paint, Picture.Renderer.Metal.Images.part(image) == nil {
                    self = .image
                    return
                }
                return nil

            case .group, .layer, .sprites, .pane: return nil
            }
        }
    }
#endif
