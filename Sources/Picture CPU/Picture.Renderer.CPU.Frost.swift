#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        package struct Frost {
            let box: Box
            let valid: Box
            let factor: Int
            let raster: Raster<Picture.Pixel>

            let clear: (raster: Raster<Picture.Pixel>, box: Box)?
        }
    }

    extension Picture.Renderer.CPU.Frost {
        init(_ canvas: Picture.Renderer.CPU.Canvas, over area: Picture.Renderer.CPU.Box, deviation: Double) {
            let grid = Grid(over: area, deviation: deviation)
            let (grown, factor, width, height) = (grid.box, grid.factor, grid.width, grid.height)
            let source = canvas.box
            func clamped(_ x: Int, _ y: Int) -> Picture.Pixel {
                guard source.area > 0 else { return .transparent }
                let cx = Swift.min(Swift.max(x, source.left), source.right - 1)
                let cy = Swift.min(Swift.max(y, source.top), source.bottom - 1)
                return canvas.pixels[source.index(cx, cy)]
            }
            var small = Picture.Renderer.CPU.Canvas(Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height), repeating: .transparent)
            let share = 1 / Float(factor * factor)
            small.update(small.box) { x, y, _ in
                guard factor > 1 else { return clamped(grown.left + x, grown.top + y) }
                var sum = SIMD4<Float>.zero
                var dy = 0
                while dy < factor {
                    var dx = 0
                    while dx < factor {
                        sum += Picture.Renderer.CPU.Spread.lanes(clamped(grown.left + x * factor + dx, grown.top + y * factor + dy))
                        dx += 1
                    }
                    dy += 1
                }
                return Picture.Renderer.CPU.Spread.pixel(sum * share)
            }
            var raster = small.raster
            if grid.deviation > 0, let spread = Picture.Renderer.CPU.Spread(deviation: grid.deviation) {
                raster = Picture.Renderer.CPU.Spread.applied(spread, spread, to: raster)
            }
            self.init(box: grown, valid: area, factor: factor, raster: raster, clear: deviation.isFinite && deviation > 0 ? (canvas.raster, canvas.box) : nil)
        }

        func read(_ x: Double, _ y: Double, frosting: Double) -> Picture.Pixel {
            let frosted = read(x, y)
            guard let clear, frosting < 1 else { return frosted }
            let sharp = Picture.Renderer.CPU.Canvas.sample(clear.raster, clear.box, x, y, edge: .extend)
            return sharp.interpolated(to: frosted, at: Float(Swift.max(frosting, 0)))
        }

        func read(_ x: Double, _ y: Double) -> Picture.Pixel {
            guard x.isFinite, y.isFinite, raster.width > 0, raster.height > 0 else { return .transparent }
            let x = valid.area > 0 ? Swift.min(Swift.max(x, Double(valid.left) + 0.5), Double(valid.right) - 0.5) : x
            let y = valid.area > 0 ? Swift.min(Swift.max(y, Double(valid.top) + 0.5), Double(valid.bottom) - 0.5) : y
            let scale = Double(factor)
            let point = Point<2, Double>(x: (x - Double(box.left)) / scale, y: (y - Double(box.top)) / scale)
            return raster.sample(at: point, .bilinear, edge: .extend) { from, to, parameter in
                from.interpolated(to: to, at: Float(parameter))
            }
        }
    }
#endif
