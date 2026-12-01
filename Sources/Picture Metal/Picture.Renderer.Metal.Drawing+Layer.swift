#if Metal && canImport(Metal)
    import Hash_Table_Primitive
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// Draws a layer on a sheet of its own, applies its effects and puts the sheet onto the canvas, over the
        /// pixels the CPU renderer visits.
        mutating func draw(
            _ layer: Picture.Layer,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            guard !Picture.Renderer.CPU.Sheet.idle(layer) else { return }
            let target = state.cpu.reach(in: canvas.box)
            guard target.area > 0 else { return }
            if try stamped(layer, on: canvas, state, target) { return }
            if try resolved(layer, on: canvas, state, target, beneath: beneath) { return }
            if try folded(layer, on: canvas, state, target, beneath: beneath) { return }
            let (sheet, last, kept) = try self.sheet(of: layer, state, target, beneath: [canvas] + beneath, deferring: true)
            let shown = last?.box ?? sheet.box
            let visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(shown) : target
            guard visit.area > 0 else {
                if !kept { retire(sheet.buffer) }
                return
            }
            var canvasBox = canvas.corners
            var visitBox = Picture.Renderer.Metal.Canvas.corners(visit)
            var sheetBox = sheet.corners
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            var mode = SIMD4<Int32>(Picture.Renderer.index(layer.operator), Picture.Renderer.index(layer.blend), state.mask == nil ? 0 : 1, 0)
            var opacity = layer.opacity
            if let last {
                var shownBox = Picture.Renderer.Metal.Canvas.corners(last.box)
                var field = try self.field(last.displacement, over: last.box, under: state.cpu.transform)
                try Self.dispatch(encoding(), held == nil, gpu.displaced, visit.width, visit.height) { encoder in
                    encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                    unsafe encoder.setBytes(&visitBox, length: 16, index: 2)
                    encoder.setBuffer(sheet.buffer, offset: 0, index: 3)
                    unsafe encoder.setBytes(&sheetBox, length: 16, index: 4)
                    encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 5)
                    unsafe encoder.setBytes(&maskBox, length: 16, index: 6)
                    unsafe encoder.setBytes(&mode, length: 16, index: 7)
                    unsafe encoder.setBytes(&opacity, length: 4, index: 8)
                    unsafe encoder.setBytes(&shownBox, length: 16, index: 9)
                    field.bind(encoder, from: 10)
                }
                retire(field.across)
                retire(field.along)
                if !kept { retire(sheet.buffer) }
                return
            }
            try Self.dispatch(encoding(), held == nil, gpu.composite, visit.width, visit.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&visitBox, length: 16, index: 2)
                encoder.setBuffer(sheet.buffer, offset: 0, index: 3)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 4)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 5)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 6)
                unsafe encoder.setBytes(&mode, length: 16, index: 7)
                unsafe encoder.setBytes(&opacity, length: 4, index: 8)
            }
            if !kept { retire(sheet.buffer) }
        }

        /// A layer's sheet over a target: the one kept from an earlier picture, or drawn now and kept once its
        /// commands finish unless drawing it read the canvases beneath; `kept` tells whether the store holds it.
        mutating func sheet(
            of layer: Picture.Layer,
            _ state: State,
            _ target: Picture.Renderer.CPU.Box,
            beneath: [Picture.Renderer.Metal.Canvas],
            deferring: Bool
        ) throws(Picture.Renderer.Error) -> (sheet: Picture.Renderer.Metal.Canvas, last: Deferred?, kept: Bool) {
            var key: Picture.Renderer.Metal.Sheets.Key?
            if Picture.Renderer.Metal.Sheets.keeps(layer) {
                key = Hash.Once(Picture.Renderer.Metal.Sheets.Drawn(transform: state.cpu.transform, target: target, studio: state.cpu.studio, layer: layer))
            }
            if let known = key, let found = stores.sheets.sheet(known) {
                if deferring || found.last == nil { return (found.sheet, found.last, true) }
                key = nil
            }
            let before = readBeneath
            readBeneath = false
            let (sheet, last) = try drawn(layer, state, target, beneath: beneath, deferring: deferring)
            var kept = false
            if let key, !readBeneath {
                drawnSheets.append((key, Picture.Renderer.Metal.Sheets.Kept(sheet: sheet, last: last)))
                kept = true
            }
            readBeneath = before || readBeneath
            return (sheet, last, kept)
        }

        /// Puts down a layer holding only one solid fill and no effects, such as a wash's cut to its shape, straight
        /// onto the canvas as its sheet would be put down, with no sheet; false for any other layer.
        mutating func stamped(
            _ layer: Picture.Layer,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            _ target: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Bool {
            guard layer.effects.isEmpty, layer.content.elements.count == 1, case .shape(let shape) = layer.content.elements[0],
                shape.stroke == nil, let fill = shape.fill, Picture.Renderer.Metal.Fallback(.shape(shape)) == nil
            else { return false }
            var solid: Picture.Color?
            var pictured: (part: Picture.Image.Part, source: Picture.Image.Source, back: Picture.Transform)?
            switch fill.paint {
            case .solid(let paint): solid = paint

            case .image(let image):
                guard let (part, source) = Picture.Renderer.Metal.Images.part(image), let inverse = state.cpu.inverse,
                    let back = Picture.Renderer.Metal.Images.back(image, inverse)
                else { return false }
                pictured = (part, source, back)

            case .linear, .radial: return false
            }
            let transform = state.cpu.transform
            guard Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse != nil else { return false }
            let sheetBox = try Picture.Renderer.CPU.Sheet.boxes(layer, [], transform, target)[0]
            let visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(sheetBox) : target
            guard visit.area > 0 else { return true }
            let inner = Picture.Renderer.CPU.State(transform: transform, mask: nil, studio: state.cpu.studio)
            var coverage = empty
            var area = Picture.Renderer.CPU.Box.empty
            if let covered = try self.covered(shape, inner, inner.reach(in: sheetBox)).first {
                switch covered.coverage {
                case .computed(let shares):
                    report(.outline)
                    coverage = try buffer(shares)
                    area = covered.area

                case .edges(let edges):
                    if !edges.ends.isEmpty {
                        coverage = try self.coverage(edges, over: covered.area)
                        area = covered.area
                    }
                }
            }
            var canvasBox = canvas.corners
            var visitBox = Picture.Renderer.Metal.Canvas.corners(visit)
            var areaBox = Picture.Renderer.Metal.Canvas.corners(area)
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            var mode = SIMD4<Int32>(Picture.Renderer.index(layer.operator), Picture.Renderer.index(layer.blend), state.mask == nil ? 0 : 1, 0)
            var opacity = layer.opacity
            if let pictured {
                let sheet = try self.sheet(of: pictured.part, pictured.source, under: state.cpu.studio)
                var sheetBox = sheet.corners
                var across = SIMD4<Float>(Float(pictured.back[0, 0]), Float(pictured.back[0, 1]), Float(pictured.back[0, 2]), 0)
                var down = SIMD4<Float>(Float(pictured.back[1, 0]), Float(pictured.back[1, 1]), Float(pictured.back[1, 2]), 0)
                try Self.dispatch(encoding(), held == nil, gpu.placed, visit.width, visit.height) { encoder in
                    encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                    unsafe encoder.setBytes(&visitBox, length: 16, index: 2)
                    encoder.setBuffer(coverage, offset: 0, index: 3)
                    unsafe encoder.setBytes(&areaBox, length: 16, index: 4)
                    encoder.setBuffer(sheet.buffer, offset: 0, index: 5)
                    encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 6)
                    unsafe encoder.setBytes(&maskBox, length: 16, index: 7)
                    unsafe encoder.setBytes(&mode, length: 16, index: 8)
                    unsafe encoder.setBytes(&opacity, length: 4, index: 9)
                    unsafe encoder.setBytes(&sheetBox, length: 16, index: 10)
                    unsafe encoder.setBytes(&across, length: 16, index: 11)
                    unsafe encoder.setBytes(&down, length: 16, index: 12)
                }
                if coverage !== empty { retire(coverage) }
                return true
            }
            guard let solid else { return false }
            var color = Self.lanes(solid.pixel)
            try Self.dispatch(encoding(), held == nil, gpu.stamp, visit.width, visit.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&visitBox, length: 16, index: 2)
                encoder.setBuffer(coverage, offset: 0, index: 3)
                unsafe encoder.setBytes(&areaBox, length: 16, index: 4)
                unsafe encoder.setBytes(&color, length: 16, index: 5)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 6)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 7)
                unsafe encoder.setBytes(&mode, length: 16, index: 8)
                unsafe encoder.setBytes(&opacity, length: 4, index: 9)
            }
            if coverage !== empty { retire(coverage) }
            return true
        }

        /// The layer's sheet with its content drawn and its effects applied, over the boxes the CPU renderer works
        /// out for it: each effect on the GPU where it has a kernel, and otherwise by the CPU on the same pixels.
        mutating func drawn(
            _ layer: Picture.Layer,
            _ state: State,
            _ target: Picture.Renderer.CPU.Box,
            beneath: [Picture.Renderer.Metal.Canvas],
            deferring: Bool = false
        ) throws(Picture.Renderer.Error) -> (sheet: Picture.Renderer.Metal.Canvas, last: Deferred?) {
            let transform = state.cpu.transform
            let plan = try Picture.Renderer.Plan(opening: layer, transform: transform, studio: state.cpu.studio, over: target, whole: true)
            let planned = plan.layers[0]
            var sheet = try canvas(plan.sheets[planned.content].box)
            // WHY: The layer's commands are its `open`, its content, its steps and its `composite`, in that order.
            var place = planned.span.lowerBound + 1
            var content = place
            while content < planned.span.upperBound - 1 {
                if case .step(let step) = plan.commands[content], step.layer == 0 { break }
                content += 1
            }
            let inner = Picture.Renderer.CPU.State(transform: transform, mask: nil, studio: state.cpu.studio)
            try run(plan, place..<content, on: sheet, State(cpu: inner, mask: nil), beneath: beneath)
            place = content
            let last = planned.span.upperBound - 1
            guard place < last, let inverse = inner.inverse else { return (sheet, nil) }
            while place < last {
                guard case .step(let step) = plan.commands[place] else { throw .unsupported }
                place += 1
                let box = plan.sheets[step.to].box
                var grains: [Picture.Effect.Grain] = []
                if case .grain(let grain) = step.effect {
                    grains.append(grain)
                    while place < last, case .step(let next) = plan.commands[place], case .grain(let grain) = next.effect, plan.sheets[next.to].box == box {
                        grains.append(grain)
                        place += 1
                    }
                }
                if deferring, grains.isEmpty, place == last, case .displacement(let displacement) = step.effect {
                    return (sheet, Deferred(displacement: displacement, box: box))
                }
                let next: Picture.Renderer.Metal.Canvas
                if grains.isEmpty {
                    let made = try Picture.Renderer.CPU.Step.steps(step.effect, transform, inverse)[step.ordinal]
                    next = try applied(made, step.effect, to: sheet, over: box, under: transform, telling: step.ordinal == 0)
                } else {
                    next = try grained(grains, sheet, over: box, under: transform)
                }
                if next.buffer !== sheet.buffer { retire(sheet.buffer) }
                sheet = next
            }
            return (sheet, nil)
        }

        /// One step of an effect applied to a sheet over a box; a step left to the CPU is told when `telling`, for
        /// the first step of its effect, so that an effect is told once.
        mutating func applied(
            _ step: Picture.Renderer.CPU.Step,
            _ effect: Picture.Effect,
            to sheet: Picture.Renderer.Metal.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform,
            telling: Bool
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            switch (step, effect) {
            case (.blur(let across, let down), .blur(let blur)):
                guard box.area > 0 else { return try canvas(box) }
                if let reduced = try self.reduced(blur, under: transform, sheet, over: box) { return reduced }
                return try blurred(across, down, sheet, over: box)

            case (.blur(let across, let down), _):
                guard box.area > 0 else { return try canvas(box) }
                return try blurred(across, down, sheet, over: box)

            case (.tone, .threshold(let threshold)):
                let result: Picture.Renderer.Metal.Canvas = if sheet.box == box { sheet } else { try copied(box, from: sheet) }
                var count = Int32(clamping: box.area)
                var level = SIMD2<Float>(threshold.level, threshold.knee)
                try Self.dispatch(encoding(), held == nil, gpu.threshold, box.area, 1) { encoder in
                    encoder.setBuffer(result.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&count, length: 4, index: 1)
                    unsafe encoder.setBytes(&level, length: 8, index: 2)
                }
                return result

            case (.tone, .grain(let grain)):
                return try grained([grain], sheet, over: box, under: transform)

            case (.field, .displacement(let displacement)):
                let result = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
                var sheetBox = sheet.corners
                var resultBox = result.corners
                var field = try self.field(displacement, over: box, under: transform)
                try Self.dispatch(encoding(), held == nil, gpu.displacement, box.width, box.height) { encoder in
                    encoder.setBuffer(sheet.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&sheetBox, length: 16, index: 1)
                    encoder.setBuffer(result.buffer, offset: 0, index: 2)
                    unsafe encoder.setBytes(&resultBox, length: 16, index: 3)
                    field.bind(encoder, from: 4)
                }
                retire(field.across)
                retire(field.along)
                return result

            case (_, .chromatic), (_, .zoom), (_, .swirl), (_, .kaleidoscope):
                return try warped(step, effect, sheet, over: box, under: transform)

            default:
                if telling, let fallback = Picture.Renderer.Metal.Fallback(effect) { report(fallback) }
                try flush()
                var cpu = Picture.Renderer.CPU.Canvas(box: sheet.box, pixels: sheet.pixels)
                if step.tones, cpu.box == box {
                    step.toned(&cpu)
                } else {
                    cpu = step.applied(to: cpu, over: box)
                }
                return try canvas(cpu)
            }
        }

        /// A sheet spread across and then down over a box: across only over the box's columns and the rows the
        /// spread down reads, and down straight over the box, so that no pixel is spread that the box leaves out.
        mutating func blurred(
            _ across: Picture.Renderer.CPU.Spread,
            _ down: Picture.Renderer.CPU.Spread,
            _ sheet: Picture.Renderer.Metal.Canvas,
            over box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            if across.still, down.still { return sheet }
            let spreadAcross = try spread(across, sheet, over: box.expanded(0, down.reach), down: false)
            let spread = try self.spread(down, spreadAcross, over: box, down: true)
            let result = spread.box == box ? spread : try copied(box, from: spread)
            if spreadAcross.buffer !== result.buffer, spreadAcross.buffer !== sheet.buffer { retire(spreadAcross.buffer) }
            if spread.buffer !== result.buffer, spread.buffer !== sheet.buffer, spread.buffer !== spreadAcross.buffer { retire(spread.buffer) }
            return result
        }

        /// Grains applied one after another to a sheet over a box, each pixel read once and written once.
        mutating func grained(
            _ grains: [Picture.Effect.Grain],
            _ sheet: Picture.Renderer.Metal.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let result = sheet.box == box ? sheet : try copied(box, from: sheet)
            let back = try Self.rows(state: transform, inverted: true)
            var across = back.across
            var down = back.down
            var shapes = grains.map { SIMD4<Float>(Float($0.size), Float($0.amount), 0, 0) }
            var seeds = grains.map { SIMD2<UInt64>($0.seed.first, $0.seed.second) }
            var count = Int32(grains.count)
            var resultBox = result.corners
            try Self.dispatch(encoding(), held == nil, gpu.grain, box.width, box.height) { encoder in
                encoder.setBuffer(result.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&resultBox, length: 16, index: 1)
                unsafe encoder.setBytes(&across, length: 16, index: 2)
                unsafe encoder.setBytes(&down, length: 16, index: 3)
                unsafe encoder.setBytes(&shapes, length: 16 * shapes.count, index: 4)
                unsafe encoder.setBytes(&seeds, length: 16 * seeds.count, index: 5)
                unsafe encoder.setBytes(&count, length: 4, index: 6)
            }
            return result
        }

        /// A layer's last step, a displacement, left for the composite to sample as it puts the sheet down.
        struct Deferred {
            let displacement: Picture.Effect.Displacement
            let box: Picture.Renderer.CPU.Box
        }

        /// The field of a displacement over a box under a transform.
        mutating func field(_ displacement: Picture.Effect.Displacement, over box: Picture.Renderer.CPU.Box, under transform: Picture.Transform) throws(Picture.Renderer.Error) -> Field {
            let back = try Self.rows(state: transform, inverted: true)
            let forth = try Self.rows(state: transform, inverted: false)
            let seeds = SIMD4<UInt64>(displacement.seed.first, displacement.seed.second, displacement.seed.first, displacement.seed.second &+ 1)
            let block = Self.block(box, back: back, frequency: displacement.frequency, phase: displacement.phase)
            return Field(
                backAcross: back.across,
                backDown: back.down,
                forthAcross: forth.across,
                forthDown: forth.down,
                field: SIMD4<Float>(Float(displacement.frequency), Float(displacement.amplitude), Float(displacement.phase), 0),
                seeds: seeds,
                across: try gradients(seed: seeds.lowHalf, block),
                along: try gradients(seed: seeds.highHalf, block),
                origins: [block.origin, block.origin],
                sizes: [block.size, block.size]
            )
        }

        /// The lattice points a displacement's noise reads over a box of raster space, as `Picture.Renderer.Lattice`
        /// finds them.
        static func block(_ box: Picture.Renderer.CPU.Box, back: (across: SIMD4<Float>, down: SIMD4<Float>), frequency: Double, phase: Double) -> Block {
            let lattice = Picture.Renderer.Lattice(box, back: back, frequency: frequency, phase: phase)
            return Block(origin: lattice.origin, size: lattice.size)
        }

        /// The gradients of a seed's noise at a block's lattice points, worked out on the GPU once for a layer
        /// instead of eight times at every pixel; an unused buffer for no block.
        mutating func gradients(seed: SIMD2<UInt64>, _ block: Block) throws(Picture.Renderer.Error) -> any MTLBuffer {
            let count = Int(block.size.x) * Int(block.size.y) * Int(block.size.z)
            guard count > 0 else { return empty }
            let table = try buffer(count * 16)
            var seed = seed
            var origin = block.origin
            var size = block.size
            try Self.dispatch(encoding(), held == nil, gpu.gradients, count, 1) { encoder in
                encoder.setBuffer(table, offset: 0, index: 0)
                unsafe encoder.setBytes(&seed, length: 16, index: 1)
                unsafe encoder.setBytes(&origin, length: 16, index: 2)
                unsafe encoder.setBytes(&size, length: 16, index: 3)
            }
            return table
        }

        /// A wide blur of a sheet over a box, spread on a grid made smaller along each axis, as `Picture.Renderer.Reduction` plans it, whose
        /// blocks begin at multiples of the factor in raster space so that they stand still when the box moves: the
        /// sheet averaged over blocks, blurred on the grid by a deviation that leaves out what the averaging and the
        /// bilinear read back add, and read back at each pixel's centre. It differs from the blur at full size by
        /// a little in a wide blur's slow change, and costs a fraction of it. Nil where neither axis is wide enough.
        mutating func reduced(
            _ blur: Picture.Effect.Blur,
            under transform: Picture.Transform,
            _ sheet: Picture.Renderer.Metal.Canvas,
            over box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas? {
            guard let plan = try Picture.Renderer.Reduction(blur, under: transform, over: box) else { return nil }
            let factors = (plan.factors.across, plan.factors.down)
            let (across, down) = (plan.across, plan.down)
            let (left, top, columns, rows) = (plan.left, plan.top, plan.columns, plan.rows)
            var grid = SIMD4<Int32>(Int32(clamping: left), Int32(clamping: top), Int32(clamping: columns), Int32(clamping: rows))
            var factor = SIMD2<Int32>(Int32(factors.0), Int32(factors.1))
            let small = Picture.Renderer.Metal.Canvas(
                box: Picture.Renderer.CPU.Box(left: 0, top: 0, right: columns, bottom: rows),
                buffer: try buffer(columns * rows * Picture.Renderer.Metal.Canvas.stride)
            )
            var sheetBox = sheet.corners
            try Self.dispatch(encoding(), held == nil, gpu.shrink, columns, rows) { encoder in
                encoder.setBuffer(sheet.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 1)
                encoder.setBuffer(small.buffer, offset: 0, index: 2)
                unsafe encoder.setBytes(&grid, length: 16, index: 3)
                unsafe encoder.setBytes(&factor, length: 8, index: 4)
            }
            let spreadAcross = try spread(across, small, over: small.box, down: false)
            let spread = try self.spread(down, spreadAcross, over: small.box, down: true)
            let result = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            var resultBox = result.corners
            try Self.dispatch(encoding(), held == nil, gpu.grow, box.width, box.height) { encoder in
                encoder.setBuffer(spread.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&grid, length: 16, index: 1)
                unsafe encoder.setBytes(&factor, length: 8, index: 2)
                encoder.setBuffer(result.buffer, offset: 0, index: 3)
                unsafe encoder.setBytes(&resultBox, length: 16, index: 4)
            }
            var retired: [any MTLBuffer] = []
            for buffer in [small.buffer, spreadAcross.buffer, spread.buffer] where !retired.contains(where: { $0 === buffer }) {
                retired.append(buffer)
                retire(buffer)
            }
            return result
        }

        /// A canvas spread along one axis, transparent beyond its edge, as `Picture.Renderer.CPU.Spread` spreads it.
        mutating func spread(
            _ spread: Picture.Renderer.CPU.Spread,
            _ source: Picture.Renderer.Metal.Canvas,
            over frame: Picture.Renderer.CPU.Box,
            down: Bool
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let columns = frame.width
            let rows = frame.height
            guard columns > 0, rows > 0 else { return source }
            guard let (offsets, parameters) = spread.taps else { return source }
            guard offsets != [0] else { return source }
            let target = Picture.Renderer.Metal.Canvas(box: frame, buffer: try buffer(frame.area * Picture.Renderer.Metal.Canvas.stride))
            var shape = SIMD4<Int32>(Int32(columns), Int32(rows), down ? 1 : 0, Int32(offsets.count))
            var frameBox = target.corners
            var sourceBox = source.corners
            let offsetBuffer = try buffer(offsets)
            let parameterBuffer = try buffer(parameters)
            try Self.dispatch(encoding(), held == nil, gpu.chain, columns, rows) { encoder in
                encoder.setBuffer(source.buffer, offset: 0, index: 0)
                encoder.setBuffer(target.buffer, offset: 0, index: 1)
                unsafe encoder.setBytes(&shape, length: 16, index: 2)
                encoder.setBuffer(offsetBuffer, offset: 0, index: 3)
                encoder.setBuffer(parameterBuffer, offset: 0, index: 4)
                unsafe encoder.setBytes(&frameBox, length: 16, index: 5)
                unsafe encoder.setBytes(&sourceBox, length: 16, index: 6)
            }
            retire(offsetBuffer)
            retire(parameterBuffer)
            return target
        }

        /// The two rows of a layer's transform, or of its inverse, as the kernels read an affine map.
        static func rows(state transform: Picture.Transform, inverted: Bool) throws(Picture.Renderer.Error) -> (across: SIMD4<Float>, down: SIMD4<Float>) {
            var map = transform
            if inverted {
                guard let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { throw .unsupported }
                map = inverse
            }
            return (
                SIMD4(Float(map[0, 0]), Float(map[0, 1]), Float(map[0, 2]), 0),
                SIMD4(Float(map[1, 0]), Float(map[1, 1]), Float(map[1, 2]), 0)
            )
        }
    }

#endif
