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
        package subscript(x: Int, y: Int) -> Float {
            let index = box.index(x, y)
            guard box.contains(x, y), index >= 0, index < values.count else { return 0 }
            return values[index]
        }
    }

    extension Picture.Renderer.CPU.Mask {
        package init(_ clip: Picture.Renderer.Plan.Clip, within outer: Self?) throws(Picture.Renderer.Error) {
            var values = clip.area.area > 0 ? try Picture.Renderer.CPU.Canvas.coverage(of: clip.path, rule: clip.rule, in: clip.area) : []
            if let outer {
                var (x, y) = (clip.area.left, clip.area.top)
                for index in values.indices {
                    values[index] *= outer[x, y]
                    x &+= 1
                    if x == clip.area.right { (x, y) = (clip.area.left, y &+ 1) }
                }
            }
            self.init(box: clip.area, values: values)
        }
    }
#endif
