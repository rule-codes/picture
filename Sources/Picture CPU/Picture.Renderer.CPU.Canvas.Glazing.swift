#if CPU
    import Picture

    extension Picture.Renderer.CPU.Canvas {
        final class Glazing {
            let glass: Picture.Glass
            let shading: Picture.Glass.Shading
            let frost: Picture.Renderer.CPU.Frost?
            let eye: Matrix<4, 4, Double>
            let bulk: Bulk?

            init(
                _ model: Picture.Scene.Model,
                _ surfaces: [Picture.Renderer.CPU.Surface],
                _ frosts: [Double: Picture.Renderer.CPU.Frost],
                studio: Picture.Studio,
                eye: Matrix<4, 4, Double>,
                lens: Picture.Renderer.CPU.Lens,
                scale: Double
            ) {
                var glass = Picture.Glass()
                if case .glass(let own, _) = model.material { glass = own }
                var bulk: Bulk?
                if let body = glass.body, let measure = Picture.Renderer.CPU.Body(model, eye: eye, lens: lens, scale: scale) {
                    bulk = (Picture.Renderer.CPU.Solid(surfaces, eye: eye), Picture.Renderer.CPU.Spectra.Indices(body), measure)
                }
                self.glass = glass
                self.shading = Picture.Glass.Shading(glass, studio: studio)
                self.frost = frosts[glass.frost]
                self.eye = eye
                self.bulk = bulk
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas.Glazing {
        typealias Bulk = (solid: Picture.Renderer.CPU.Solid, spectra: Picture.Renderer.CPU.Spectra.Indices, measure: Picture.Renderer.CPU.Body)
    }
#endif
