#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        package struct State {
            package var transform: Picture.Transform
            package var mask: Mask?
            package var studio: Picture.Studio = .dark

            package var beneath: [Canvas] = []

            package init(transform: Picture.Transform, mask: Mask?, studio: Picture.Studio = .dark, beneath: [Canvas] = []) {
                self.transform = transform
                self.mask = mask
                self.studio = studio
                self.beneath = beneath
            }
        }
    }

    extension Picture.Renderer.CPU.State {
        package var inverse: Picture.Transform? {
            do throws(Matrix<2, 3, Double>.Error) {
                return try transform.inverted()
            } catch {
                return nil
            }
        }

        package func reach(in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            guard let mask else { return box }
            return box.intersection(mask.box)
        }

        func share(_ x: Int, _ y: Int) -> Float? {
            mask?[x, y]
        }
    }
#endif
