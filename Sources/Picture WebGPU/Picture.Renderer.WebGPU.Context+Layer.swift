#if WebGPU
    import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Context {
        /// One step of an effect applied to a sheet over a box. A step with no kernel here is refused.
        mutating func applied(
            _ step: Picture.Renderer.CPU.Step,
            _ effect: Picture.Effect,
            to sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            switch (step, effect) {
            case (.blur(let across, let down), .blur(let blur)):
                guard box.area > 0 else { return try canvas(box) }
                if let reduced = try self.reduced(blur, under: transform, sheet, over: box) { return reduced }
                return try blurred(across, down, sheet, over: box)

            case (.blur(let across, let down), _):
                guard box.area > 0 else { return try canvas(box) }
                return try blurred(across, down, sheet, over: box)

            case (.tone, .threshold(let threshold)):
                guard box.area <= Self.row else { throw .unsupported }
                try settle(sheet)
                let result = sheet.box == box ? sheet : try copied(box, from: sheet)
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.place(result.place)
                bound.value(Int32(clamping: box.area))
                bound.value(SIMD2<Float>(threshold.level, threshold.knee))
                try dispatch("threshold", box.area, 1, bound)
                return result

            case (.tone, .grain(let grain)):
                return try grained([grain], sheet, over: box, under: transform)

            case (.field, .displacement(let displacement)):
                guard let back = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { throw .unsupported }
                func rows(_ map: Picture.Transform) -> (across: SIMD4<Float>, down: SIMD4<Float>) {
                    (SIMD4(Float(map[0, 0]), Float(map[0, 1]), Float(map[0, 2]), 0), SIMD4(Float(map[1, 0]), Float(map[1, 1]), Float(map[1, 2]), 0))
                }
                let lattice = Picture.Renderer.Lattice(box, back: rows(back), frequency: displacement.frequency, phase: displacement.phase)
                let seeds = [displacement.seed.first, displacement.seed.second, displacement.seed.first, displacement.seed.second &+ 1]
                var values = Picture.Renderer.WebGPU.Bound()
                values.value(box.corners)
                values.value(rows(back).across)
                values.value(rows(back).down)
                values.value(rows(transform).across)
                values.value(rows(transform).down)
                values.value(SIMD4<Float>(Float(displacement.frequency), Float(displacement.amplitude), Float(displacement.phase), 0))
                values.value(seeds)
                let field = Picture.Renderer.WebGPU.Field(stage: "drift", frame: box, values: values.words)
                let drift: Shader.WebGPU.Texture
                if let found = fields[field] {
                    drift = found.texture
                } else {
                    let across = try gradients(seed: Array(seeds[0..<2]), lattice)
                    let along = try gradients(seed: Array(seeds[2..<4]), lattice)
                    values.place(across)
                    values.place(along)
                    values.value([lattice.origin, lattice.origin])
                    values.value([lattice.size, lattice.size])
                    drift = try filled("drift", over: box, values)
                    retire(across)
                    retire(along)
                }
                fields[field] = (drift, number)
                let texture = try texture(of: sheet)
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.value(box.corners)
                bound.value(sheet.box.corners)
                return try staged("shifted", over: box, bound, textures: [texture, drift])

            default:
                throw .unsupported
            }
        }

        /// The gradients of a seed's noise at a lattice's points, worked out on the GPU once for a layer; a place
        /// no kernel reads for a lattice with no points.
        mutating func gradients(seed: [UInt64], _ lattice: Picture.Renderer.Lattice) throws(Picture.Renderer.Error) -> UInt32 {
            let count = lattice.count
            guard count > 0 else { return empty }
            let table = try take(words: count * 4)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(table)
            bound.value(seed)
            bound.value(lattice.origin)
            bound.value(lattice.size)
            try dispatch("gradients", count, 1, bound)
            return table
        }

        /// A sheet spread across and then down over a box: across only over the box's columns and the rows the
        /// spread down reads, and down straight over the box.
        mutating func blurred(
            _ across: Picture.Renderer.CPU.Spread,
            _ down: Picture.Renderer.CPU.Spread,
            _ sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            if across.still, down.still { return sheet }
            let spreadAcross = try spread(across, sheet, over: box.expanded(0, down.reach), down: false)
            let spread = try self.spread(down, spreadAcross, over: box, down: true)
            if spread.box != box { try settle(spread) }
            let result = spread.box == box ? spread : try copied(box, from: spread)
            if spreadAcross.place != result.place, spreadAcross.place != sheet.place { retire(spreadAcross.place) }
            if spread.place != result.place, spread.place != sheet.place, spread.place != spreadAcross.place { retire(spread.place) }
            return result
        }

        /// The most grains one run of the grain kernel applies.
        static var grains: Int { 4 }

        /// Grains applied one after another to a sheet over a box, four to a run of the kernel.
        mutating func grained(
            _ grains: [Picture.Effect.Grain],
            _ sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            var result = sheet
            guard let back = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { throw .unsupported }
            var first = 0
            while first < grains.count {
                let some = grains[first..<Swift.min(first + Self.grains, grains.count)]
                var values = Picture.Renderer.WebGPU.Bound()
                values.value(box.corners)
                values.value(SIMD4<Float>(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0))
                values.value(SIMD4<Float>(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0))
                values.value(some.map { SIMD4<Float>(Float($0.size), Float($0.amount), 0, 0) })
                values.value(some.flatMap { [$0.seed.first, $0.seed.second] })
                values.value(Int32(some.count))
                let field = Picture.Renderer.WebGPU.Field(stage: "grit", frame: box, values: values.words)
                let changes: Shader.WebGPU.Texture
                if let found = fields[field] {
                    changes = found.texture
                } else {
                    changes = try filled("grit", over: box, values)
                }
                fields[field] = (changes, number)
                let texture = try texture(of: result)
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.value(box.corners)
                bound.value(result.box.corners)
                bound.value(Int32(some.count))
                let made = try staged("grained", over: box, bound, textures: [texture, changes])
                if result.place != sheet.place { retire(result.place) }
                result = made
                first += Self.grains
            }
            return result
        }

        /// A wide blur of a sheet over a box, spread on a grid made smaller, as `Picture.Renderer.Reduction` plans
        /// it: the sheet averaged over blocks, blurred on the grid and read back at each pixel's centre. Nil where
        /// neither axis is wide enough.
        mutating func reduced(
            _ blur: Picture.Effect.Blur,
            under transform: Picture.Transform,
            _ sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas? {
            guard let plan = try Picture.Renderer.Reduction(blur, under: transform, over: box) else { return nil }
            try settle(sheet)
            let grid = SIMD4<Int32>(Int32(clamping: plan.left), Int32(clamping: plan.top), Int32(clamping: plan.columns), Int32(clamping: plan.rows))
            let factor = SIMD2<Int32>(Int32(plan.factors.across), Int32(plan.factors.down))
            let smallBox = Picture.Renderer.CPU.Box(left: 0, top: 0, right: plan.columns, bottom: plan.rows)
            let small = Picture.Renderer.WebGPU.Canvas(box: smallBox, place: try take(words: smallBox.area * Picture.Renderer.WebGPU.Canvas.words))
            var shrink = Picture.Renderer.WebGPU.Bound()
            shrink.place(sheet.place)
            shrink.value(sheet.box.corners)
            shrink.place(small.place)
            shrink.value(grid)
            shrink.value(factor)
            try dispatch("shrink", plan.columns, plan.rows, shrink)
            let spreadAcross = try spread(plan.across, small, over: small.box, down: false)
            let spread = try self.spread(plan.down, spreadAcross, over: small.box, down: true)
            try settle(spread)
            let result = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            var grow = Picture.Renderer.WebGPU.Bound()
            grow.place(spread.place)
            grow.value(grid)
            grow.value(factor)
            grow.place(result.place)
            grow.value(result.box.corners)
            try dispatch("grow", box.width, box.height, grow)
            retire(small.place)
            retire(spreadAcross.place)
            retire(spread.place)
            return result
        }

        /// A canvas spread along one axis, transparent beyond its edge, as `Picture.Renderer.CPU.Spread` spreads it.
        mutating func spread(
            _ spread: Picture.Renderer.CPU.Spread,
            _ source: Picture.Renderer.WebGPU.Canvas,
            over frame: Picture.Renderer.CPU.Box,
            down: Bool
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let columns = frame.width
            let rows = frame.height
            guard columns > 0, rows > 0 else { return source }
            guard let (offsets, parameters) = spread.taps, offsets != [0] else { return source }
            let texture = try texture(of: source)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.value(frame.corners)
            bound.value(source.box.corners)
            bound.value(SIMD4<Int32>(Int32(columns), Int32(rows), down ? 1 : 0, Int32(offsets.count)))
            bound.place(try take(offsets))
            bound.place(try take(parameters))
            return try staged("spread", over: frame, bound, textures: [texture])
        }
    }
#endif
