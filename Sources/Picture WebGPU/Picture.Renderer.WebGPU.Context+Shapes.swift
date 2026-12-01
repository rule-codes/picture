#if WebGPU
    import Picture
    import Picture_CPU
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Context {
        /// What a shape's paints put down, `covered(_:_:_:binned:)`, taken from an equal shape of this picture or
        /// the one before where there was one, with this shape's paints; and the number it is held under.
        mutating func laid(
            _ shape: Picture.Shape,
            _ transform: Picture.Transform,
            _ reach: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> (name: Int, covered: [Picture.Renderer.WebGPU.Covered]) {
            let key = Picture.Renderer.WebGPU.Covered.Key(shape, transform, reach)
            var covered: [Picture.Renderer.WebGPU.Covered]
            let name: Int
            if let found = known[key], let one = held[found] {
                name = found
                covered = one.covered
                held[found]?.seen = number
            } else {
                covered = try Self.covered(shape, transform, reach, binned: false)
                name = next
                next += 1
                known[key] = name
                held[name] = .init(key: key, covered: covered, spots: nil, seen: number)
            }
            for index in covered.indices {
                guard let paint = covered[index].stroke ? shape.stroke?.paint : shape.fill?.paint else { continue }
                covered[index].paint = paint
            }
            return (name, covered)
        }

        /// What a shape's fill and then its stroke put down within a reach of raster space, under a transform: a
        /// fill's path flattened in raster space and a stroke's pieces made of its flattened path, as edges whose
        /// coverage the GPU works out. A stroke the edges leave out has its outline and coverage worked out here
        /// as the renderer in pure Swift works them out, before any command is sent.
        static func covered(
            _ shape: Picture.Shape,
            _ transform: Picture.Transform,
            _ reach: Picture.Renderer.CPU.Box,
            binned: Bool = true
        ) throws(Picture.Renderer.Error) -> [Picture.Renderer.WebGPU.Covered] {
            let cpu = Picture.Renderer.CPU.State(transform: transform, mask: nil)
            guard cpu.inverse != nil else {
                _ = try Picture.Renderer.CPU.Canvas.paints(of: shape, cpu)
                return []
            }
            var covered: [Picture.Renderer.WebGPU.Covered] = []
            if let fill = shape.fill {
                let path = shape.path.transformed(by: transform)
                let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach)
                if area.area > 0 {
                    let rings = try Picture.Renderer.Edges.filling(path)
                    let made = Picture.Renderer.Edges(rings, evenOdd: fill.rule == .evenodd, in: area)
                    let edges = binned ? made.binned(rows: area.height) : made
                    covered.append(.init(paint: fill.paint, area: area, coverage: .edges(edges)))
                }
            }
            if let stroke = shape.stroke {
                let tolerance = Picture.Renderer.Edges.tolerance(transform)
                let outer = Picture.Renderer.CPU.Canvas.bounds(of: .shape(Picture.Shape(shape.path, stroke: stroke)), transform)
                if let outer, let rings = try Picture.Renderer.Edges.stroking(shape.path, with: stroke.pen, tolerance: tolerance) {
                    let area = outer.intersection(reach)
                    if area.area > 0 {
                        let made = Picture.Renderer.Edges(rings, under: transform, evenOdd: false, in: area)
                        let edges = binned ? made.binned(rows: area.height) : made
                        covered.append(.init(paint: stroke.paint, area: area, coverage: .edges(edges), stroke: true))
                    }
                } else {
                    for (path, rule, paint) in try Picture.Renderer.CPU.Canvas.paints(of: Picture.Shape(shape.path, stroke: stroke), cpu) {
                        let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach)
                        guard area.area > 0 else { continue }
                        let shares = try Picture.Renderer.CPU.Canvas.coverage(of: path, rule: rule, in: area)
                        covered.append(.init(paint: paint, area: area, coverage: .computed(shares), stroke: true))
                    }
                }
            }
            return covered
        }

        /// Puts what one paint of a shape covers over a canvas, by its coverage at a spot of the atlas.
        mutating func draw(
            _ covered: Picture.Renderer.WebGPU.Covered,
            _ spot: Picture.Renderer.WebGPU.Atlas.Spot,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ state: Picture.Renderer.WebGPU.State
        ) throws(Picture.Renderer.Error) {
            guard let inverse = state.cpu.inverse else { return }
            if case .image(let image) = covered.paint {
                try paint(image, spot, inverse, on: canvas, state)
            } else {
                try paint(covered.paint, spot, inverse, on: canvas, state)
            }
        }

        /// Puts a paint over a canvas, at each pixel of a spot's area by its coverage there.
        mutating func paint(
            _ paint: Picture.Paint,
            _ spot: Picture.Renderer.WebGPU.Atlas.Spot,
            _ inverse: Picture.Transform,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ state: Picture.Renderer.WebGPU.State
        ) throws(Picture.Renderer.Error) {
            let area = spot.area
            var kind = SIMD4<Int32>(0, state.mask == nil ? 0 : 1, 0, 0)
            var color = SIMD4<Float>.zero
            var gradient = SIMD4<Float>.zero
            var ramp: Picture.Gradient.Ramp?
            let map = (xx: inverse[0, 0], xy: inverse[0, 1], x0: inverse[0, 2], yx: inverse[1, 0], yy: inverse[1, 1], y0: inverse[1, 2])
            switch paint {
            case .solid(let solid):
                color = solid.pixel.lanes

            case .linear(let linear):
                let made = Picture.Gradient.Ramp(linear.gradient)
                let across = linear.end[0] - linear.start[0]
                let down = linear.end[1] - linear.start[1]
                let length = across * across + down * down
                if length > 0 {
                    kind[0] = 1
                    ramp = made
                    gradient = SIMD4(
                        Float((map.xx * across + map.yx * down) / length),
                        Float((map.xy * across + map.yy * down) / length),
                        Float(((map.x0 - linear.start[0]) * across + (map.y0 - linear.start[1]) * down) / length),
                        0
                    )
                } else {
                    color = made.pixel(at: Float(0.0)).lanes
                }

            case .radial(let radial):
                let made = Picture.Gradient.Ramp(radial.gradient)
                let radius = radial.radius
                if radius > 0 {
                    kind[0] = 2
                    ramp = made
                    color = SIMD4(Float(map.xx / radius), Float(map.xy / radius), Float((map.x0 - radial.center[0]) / radius), 0)
                    gradient = SIMD4(Float(map.yx / radius), Float(map.yy / radius), Float((map.y0 - radial.center[1]) / radius), 0)
                } else {
                    color = made.pixel(at: Float(0.0)).lanes
                }

            case .image:
                return
            }
            kind[2] = Int32(ramp?.pixels.count ?? 0)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            bound.value(area.corners)
            bound.place(empty)
            bound.place(state.mask?.place ?? empty)
            bound.value(state.mask?.box.corners ?? .zero)
            bound.value(kind)
            bound.value(color)
            bound.value(gradient)
            if let ramp {
                bound.place(try take(ramp.bounds))
                bound.place(try take(ramp.reciprocals))
                bound.place(try take(ramp.pixels.map(\.lanes)))
            } else {
                bound.place(empty)
                bound.place(empty)
                bound.place(empty)
            }
            bound.value(spot.corner)
            bound.value(spot.sides)
            guard let within = Self.within(area, of: canvas) else { return }
            try draw(.init(vertex: "whole", fragment: "brush", blend: .over), vertices: 3, bound, textures: [pages[spot.page ?? 0]], within: within, on: canvas)
        }
    }
#endif
