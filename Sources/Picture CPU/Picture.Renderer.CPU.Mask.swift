#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// The share of each pixel a clip leaves open, over a box; 0 outside it.
        package struct Mask {
            package var box: Box
            package var values: [Float]

            package init(box: Box, values: [Float]) {
                self.box = box
                self.values = values
            }
        }
    }

    extension Picture.Renderer.CPU.Mask {
        /// The share at a pixel of raster space.
        subscript(x: Int, y: Int) -> Float {
            box.contains(x, y) ? values[box.index(x, y)] : 0
        }
    }

    extension Picture.Renderer.CPU.Mask {
        /// The mask of a plan's clip: the share of each pixel of its area its path covers, times the share the clip
        /// around it leaves open.
        package init(_ clip: Picture.Renderer.Plan.Clip, within outer: Self?) throws(Picture.Renderer.Error) {
            var values = clip.area.area > 0 ? try Picture.Renderer.CPU.Canvas.coverage(of: clip.path, rule: clip.rule, in: clip.area) : []
            if let outer {
                var y = clip.area.top
                while y < clip.area.bottom {
                    var x = clip.area.left
                    while x < clip.area.right {
                        values[clip.area.index(x, y)] *= outer[x, y]
                        x += 1
                    }
                    y += 1
                }
            }
            self.init(box: clip.area, values: values)
        }
    }
#endif
