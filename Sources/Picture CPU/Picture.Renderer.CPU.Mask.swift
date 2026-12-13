#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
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
        subscript(x: Int, y: Int) -> Float {
            box.contains(x, y) ? values[box.index(x, y)] : 0
        }
    }

    extension Picture.Renderer.CPU.Mask {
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
