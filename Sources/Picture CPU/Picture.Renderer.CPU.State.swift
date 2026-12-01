#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// Where an element draws: the transform from its space into raster space, and the clips around it.
        package struct State {
            package var transform: Picture.Transform
            package var mask: Mask?
            package var studio: Picture.Studio = .dark

            /// The canvases beneath the one being drawn on, nearest first: for each layer the element stands in, the
            /// canvas that layer's sheet goes onto, as it stood when the layer began. Empty on the raster itself.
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
        /// The transform from raster space back into the element's space, or nil when it squashes the plane.
        package var inverse: Picture.Transform? {
            do throws(Matrix<2, 3, Double>.Error) {
                return try transform.inverted()
            } catch {
                return nil
            }
        }

        /// The pixels the element may change in a canvas of a box.
        package func reach(in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            guard let mask else { return box }
            return box.intersection(mask.box)
        }

        /// The share of a pixel the clips leave open, nil where there are no clips.
        func share(_ x: Int, _ y: Int) -> Float? {
            mask?[x, y]
        }
    }
#endif
