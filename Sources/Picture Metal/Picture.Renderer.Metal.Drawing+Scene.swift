#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// What every kernel of a scene reads, laid out as the kernels' `Staged`.
        struct Staging {
            var canvasBox: SIMD4<Int32>
            var area: SIMD4<Int32>
            var maskBox: SIMD4<Int32>
            var beforeBox: SIMD4<Int32> = .zero
            var counts: SIMD4<Int32>
            var depth: SIMD4<Float> = .zero
            var haze: SIMD4<Float> = .zero
            var linear: SIMD4<Float> = .zero
            var floor: SIMD4<Float> = .zero
            var horizon: SIMD4<Float> = .zero
            var ceiling: SIMD4<Float> = .zero

            init(_ canvas: Picture.Renderer.Metal.Canvas, _ area: Picture.Renderer.CPU.Box, _ mask: Mask?, side: Int) {
                canvasBox = canvas.corners
                self.area = Picture.Renderer.Metal.Canvas.corners(area)
                maskBox = mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
                counts = SIMD4(Int32(Picture.Renderer.CPU.Staged.samples), Int32(side), Int32((area.width + side - 1) / side), mask == nil ? 0 : 1)
            }
        }

        mutating func listed(_ listed: Picture.Renderer.CPU.Staged.Listed) throws(Picture.Renderer.Error) -> Listed {
            Listed(rows: try buffer(listed.rows), offsets: try buffer(listed.offsets), numbers: try buffer(listed.numbers))
        }

        mutating func retire(_ listed: Listed) {
            retire(listed.rows)
            retire(listed.offsets)
            retire(listed.numbers)
        }

        /// Draws a scene: its opaque models, then its glass's shadows and its glass, as the renderer in pure Swift
        /// draws them, every ray of the glass traced on the GPU.
        mutating func draw(
            _ scene: Picture.Scene,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            guard let staged = Picture.Renderer.CPU.Staged(scene, state.cpu, in: canvas.box) else { return }
            let transform = state.cpu.transform
            let studio = state.cpu.studio
            var staging = Staging(canvas, staged.area, state.mask, side: Picture.Renderer.CPU.Staged.side)
            staging.depth = staged.depth
            staging.haze = staged.haze
            staging.linear = SIMD4(Float(transform[0, 0]), Float(transform[0, 1]), Float(transform[1, 0]), Float(transform[1, 1]))
            staging.light(studio)
            let opaque = try listed(staged.opaque)
            if !staged.opaque.isEmpty { try stage(staged, opaque, staging, on: canvas, state) }
            if !staged.glass.isEmpty { try glaze(scene, staged, opaque, &staging, on: canvas, state, beneath: beneath) }
            retire(opaque)
        }

        /// A studio's lights, five rows each.
        static func lights(_ studio: Picture.Studio) -> [SIMD4<Float>] {
            var lights: [SIMD4<Float>] = []
            func row(_ vector: Vector<3, Double>, _ last: Double) -> SIMD4<Float> {
                SIMD4(Float(vector[0]), Float(vector[1]), Float(vector[2]), Float(last))
            }
            for light in studio.lights {
                lights.append(row(light.radiance, light.softness))
                lights.append(row(light.direction.vector, light.width))
                lights.append(row(light.across.vector, light.height))
                lights.append(row(light.up.vector, light.bars == nil ? 0 : 1))
                lights.append(light.bars.map { SIMD4(Float(Int(clamping: $0.columns)), Float(Int(clamping: $0.rows)), Float($0.thickness), 0) } ?? .zero)
            }
            return lights
        }

        /// Draws a scene's opaque models.
        mutating func stage(
            _ staged: Picture.Renderer.CPU.Staged,
            _ opaque: Listed,
            _ staging: Staging,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State
        ) throws(Picture.Renderer.Error) {
            var staging = staging
            let bounds = staged.ramps.flatMap(\.bounds)
            let reciprocals = staged.ramps.flatMap(\.reciprocals)
            let shades = try buffer(staged.shades)
            let boundBuffer = try buffer(bounds)
            let reciprocalBuffer = try buffer(reciprocals)
            let stops = try buffer(staged.ramps.flatMap(\.pixels))
            try Self.dispatch(encoding(), held == nil, gpu.staged, staged.area.width, staged.area.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                opaque.bind(encoder, from: 2)
                encoder.setBuffer(shades, offset: 0, index: 5)
                encoder.setBuffer(boundBuffer, offset: 0, index: 6)
                encoder.setBuffer(reciprocalBuffer, offset: 0, index: 7)
                encoder.setBuffer(stops, offset: 0, index: 8)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 9)
            }
            for buffer in [shades, boundBuffer, reciprocalBuffer, stops] { retire(buffer) }
        }

        /// The picture an element on a canvas sees over an area: the canvases beneath, the farthest first, and the
        /// canvas over them.
        mutating func seen(
            over area: Picture.Renderer.CPU.Box,
            on canvas: Picture.Renderer.Metal.Canvas,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            guard let outermost = beneath.last else { return try copied(area.intersection(canvas.box), from: canvas) }
            readBeneath = true
            let seen = try copied(area.intersection(outermost.box), from: outermost)
            for over in beneath.dropLast().reversed() + [canvas] {
                var seenBox = seen.corners
                var overBox = over.corners
                var noBox = SIMD4<Int32>.zero
                var mode = SIMD4<Int32>(Picture.Renderer.index(W3C.Compositing.Operator.sourceOver), Picture.Renderer.index(W3C.Compositing.BlendMode.normal), 0, 0)
                var opacity: Float = 1
                try Self.dispatch(encoding(), held == nil, gpu.composite, seen.box.width, seen.box.height) { encoder in
                    encoder.setBuffer(seen.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&seenBox, length: 16, index: 1)
                    unsafe encoder.setBytes(&seenBox, length: 16, index: 2)
                    encoder.setBuffer(over.buffer, offset: 0, index: 3)
                    unsafe encoder.setBytes(&overBox, length: 16, index: 4)
                    encoder.setBuffer(empty, offset: 0, index: 5)
                    unsafe encoder.setBytes(&noBox, length: 16, index: 6)
                    unsafe encoder.setBytes(&mode, length: 16, index: 7)
                    unsafe encoder.setBytes(&opacity, length: 4, index: 8)
                }
            }
            return seen
        }

        /// What a glass of a frost reads of the picture before it, over an area.
        mutating func frost(
            _ before: Picture.Renderer.Metal.Canvas,
            over area: Picture.Renderer.CPU.Box,
            deviation: Double
        ) throws(Picture.Renderer.Error) -> (sheet: any MTLBuffer, level: Level) {
            var level = Level()
            level.valid = Picture.Renderer.Metal.Canvas.corners(area)
            guard deviation.isFinite, deviation > 0 else {
                level.box = before.corners
                level.size = SIMD4(Int32(clamping: before.box.width), Int32(clamping: before.box.height), 1, 0)
                return (before.buffer, level)
            }
            let grid = Picture.Renderer.CPU.Frost.Grid(over: area, deviation: deviation)
            level.box = Picture.Renderer.Metal.Canvas.corners(grid.box)
            level.size = SIMD4(Int32(clamping: grid.width), Int32(clamping: grid.height), Int32(clamping: grid.factor), 1)
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: grid.width, bottom: grid.height)
            let small = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            var beforeBox = before.corners
            try Self.dispatch(encoding(), held == nil, gpu.frosted, grid.width, grid.height) { encoder in
                encoder.setBuffer(before.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&beforeBox, length: 16, index: 1)
                encoder.setBuffer(small.buffer, offset: 0, index: 2)
                unsafe encoder.setBytes(&level, length: MemoryLayout<Level>.stride, index: 3)
            }
            guard grid.deviation > 0, let spread = Picture.Renderer.CPU.Spread(deviation: grid.deviation) else { return (small.buffer, level) }
            let across = try self.spread(spread, small, over: box, down: false)
            if across.buffer !== small.buffer { retire(small.buffer) }
            let down = try self.spread(spread, across, over: box, down: true)
            if down.buffer !== across.buffer { retire(across.buffer) }
            return (down.buffer, level)
        }

        /// Draws a scene's glass and its shadows.
        mutating func glaze(
            _ scene: Picture.Scene,
            _ staged: Picture.Renderer.CPU.Staged,
            _ opaque: Listed,
            _ staging: inout Staging,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            let area = staged.area
            let widest = staged.frosts.reduce(0) { Swift.max($0, $1.isFinite ? $1 : 0) }
            let margin = staged.aside + Int(Swift.min(4 * widest, 4096).rounded(.up)) + 16
            let before = try seen(over: area.expanded(margin, margin), on: canvas, beneath: beneath)
            let around = area.expanded(staged.aside, staged.aside).intersection(before.box)
            staging.beforeBox = before.corners
            let glass = try listed(staged.glass)
            if !scene.shadows.isEmpty { try shadow(scene.shadows, staged, glass, opaque, staging, on: canvas, state) }

            var sheets: [any MTLBuffer] = []
            var levels: [Level] = []
            for deviation in staged.frosts {
                let (sheet, level) = try frost(before, over: around, deviation: deviation)
                sheets.append(sheet)
                levels.append(level)
            }
            let shown = sheets
            let spectra = Picture.Renderer.CPU.Staged.spectra
            let lights = Self.lights(state.cpu.studio)
            let models = try buffer(staged.models)
            let nodes = try buffer(staged.nodes)
            let solids = try buffer(staged.solids)
            let indices = try buffer(staged.indices)
            let weights = try buffer(spectra.weights)
            let places = try buffer(spectra.places)
            let lamps = try buffer(lights)
            let frosts = try buffer(levels)
            var bound = staging
            try Self.dispatch(encoding(), held == nil, gpu.glazed, area.width, area.height, group: (8, 8)) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&bound, length: Staging.bytes, index: 1)
                glass.bind(encoder, from: 2)
                opaque.bind(encoder, from: 5)
                for (index, buffer) in [models, nodes, solids, indices, weights, places, lamps].enumerated() {
                    encoder.setBuffer(buffer, offset: 0, index: 8 + index)
                }
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 15)
                encoder.setBuffer(before.buffer, offset: 0, index: 16)
                (0..<4).forEach { index in encoder.setBuffer(index < shown.count ? shown[index] : empty, offset: 0, index: 17 + index) }
                encoder.setBuffer(frosts, offset: 0, index: 21)
            }
            for buffer in [models, nodes, solids, indices, weights, places, lamps, frosts, before.buffer] { retire(buffer) }
            for sheet in sheets where sheet !== before.buffer { retire(sheet) }
            retire(glass)
        }

        /// Draws the shadows of a scene's glass from the distance to its outline.
        mutating func shadow(
            _ shadows: [Picture.Glass.Shadow],
            _ staged: Picture.Renderer.CPU.Staged,
            _ glass: Listed,
            _ opaque: Listed,
            _ staging: Staging,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State
        ) throws(Picture.Renderer.Error) {
            let box = staged.outlined
            guard box.area > 0 else { return }
            var staging = staging
            var corners = Picture.Renderer.Metal.Canvas.corners(box)
            let fine = Picture.Renderer.CPU.Staged.fine
            let columns = box.width * fine
            let rows = box.height * fine
            var shape = SIMD4<Int32>(Int32(clamping: columns), Int32(clamping: rows), Int32(clamping: staged.reach * fine), 0)
            let inner = try buffer(columns * rows)
            let found = try buffer(columns * rows * 4)
            let distances = try buffer(columns * rows * 4)
            try Self.dispatch(encoding(), held == nil, gpu.silhouette, columns, rows) { encoder in
                encoder.setBuffer(inner, offset: 0, index: 0)
                unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                glass.bind(encoder, from: 2)
                opaque.bind(encoder, from: 5)
                unsafe encoder.setBytes(&corners, length: 16, index: 8)
            }
            try Self.dispatch(encoding(), held == nil, gpu.columns, columns, rows) { encoder in
                encoder.setBuffer(inner, offset: 0, index: 0)
                encoder.setBuffer(found, offset: 0, index: 1)
                unsafe encoder.setBytes(&shape, length: 16, index: 2)
            }
            try Self.dispatch(encoding(), held == nil, gpu.rows, columns, rows) { encoder in
                encoder.setBuffer(inner, offset: 0, index: 0)
                encoder.setBuffer(found, offset: 0, index: 1)
                encoder.setBuffer(distances, offset: 0, index: 2)
                unsafe encoder.setBytes(&shape, length: 16, index: 3)
            }
            let transform = state.cpu.transform
            let scale = abs(transform.linear.determinant).squareRoot()
            for shadow in shadows where shadow.color.alpha > 0 {
                var color = Self.lanes(shadow.color.with(alpha: 1).pixel)
                var cast = SIMD4<Float>(
                    shadow.color.alpha,
                    Float(shadow.softness * scale),
                    Float(transform[0, 0] * shadow.offset[0] + transform[0, 1] * shadow.offset[1]),
                    Float(transform[1, 0] * shadow.offset[0] + transform[1, 1] * shadow.offset[1])
                )
                try Self.dispatch(encoding(), held == nil, gpu.shadowed, box.width, box.height) { encoder in
                    encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                    encoder.setBuffer(distances, offset: 0, index: 2)
                    unsafe encoder.setBytes(&corners, length: 16, index: 3)
                    unsafe encoder.setBytes(&color, length: 16, index: 4)
                    unsafe encoder.setBytes(&cast, length: 16, index: 5)
                    encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 6)
                }
            }
            for buffer in [inner, found, distances] { retire(buffer) }
        }
    }

    extension Picture.Renderer.Metal.Drawing.Staging {
        /// Takes on what a studio's backdrop shows.
        mutating func light(_ studio: Picture.Studio) {
            func colour(_ radiance: Vector<3, Double>, _ last: Double) -> SIMD4<Float> {
                SIMD4(Float(radiance[0]), Float(radiance[1]), Float(radiance[2]), Float(last))
            }
            floor = colour(studio.backdrop.floor, Swift.max(studio.backdrop.band, 0))
            horizon = colour(studio.backdrop.horizon, Double(studio.lights.count))
            ceiling = colour(studio.backdrop.ceiling, 0)
        }

        /// How many bytes of it a kernel reads.
        static var bytes: Int { MemoryLayout<Self>.stride }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// The side of the tiles sprites are sorted into, in pixels.
        static var tile: Int { 16 }

        /// Adds sprites' light to a canvas, each tile of it reading the sprites that can reach it.
        mutating func draw(_ sprites: Picture.Sprites, on canvas: Picture.Renderer.Metal.Canvas, _ state: State) throws(Picture.Renderer.Error) {
            guard let inverse = state.cpu.inverse else { return }
            let transform = state.cpu.transform
            let whole = state.cpu.reach(in: canvas.box)
            let profile: Float = sprites.profile == .soft ? 1 : 0
            var rows: [SIMD4<Float>] = []
            var reaches: [Picture.Renderer.CPU.Box] = []
            var area = Picture.Renderer.CPU.Box.empty
            var shown: [(sprite: Picture.Sprites.Sprite, centre: (x: Double, y: Double), reach: Picture.Renderer.CPU.Box)] = []
            let span = (
                (transform[0, 0] * transform[0, 0] + transform[0, 1] * transform[0, 1]).squareRoot(),
                (transform[1, 0] * transform[1, 0] + transform[1, 1] * transform[1, 1]).squareRoot()
            )
            for sprite in sprites.sprites where sprite.radius > 0 {
                let x = transform[0, 0] * sprite.center[0] + transform[0, 1] * sprite.center[1] + transform[0, 2]
                let y = transform[1, 0] * sprite.center[0] + transform[1, 1] * sprite.center[1] + transform[1, 2]
                let reach = Picture.Renderer.CPU.Box(x: x - span.0 * sprite.radius, x + span.0 * sprite.radius, y: y - span.1 * sprite.radius, y + span.1 * sprite.radius)
                    .expanded(1, 1).intersection(whole)
                guard reach.area > 0 else { continue }
                area = area.union(reach)
                shown.append((sprite, (x, y), reach))
            }
            guard area.area > 0 else { return }
            for (sprite, centre, reach) in shown {
                rows.append(SIMD4(Float(centre.x - Double(area.left)), Float(centre.y - Double(area.top)), Float(1 / sprite.radius), profile))
                rows.append(Self.lanes(sprite.color.pixel))
                reaches.append(reach)
            }
            let side = Self.tile
            let columns = (area.width + side - 1) / side
            let tiles = columns * ((area.height + side - 1) / side)
            func each(_ reach: Picture.Renderer.CPU.Box, _ body: (Int) -> Void) {
                ((reach.top - area.top) / side...(reach.bottom - 1 - area.top) / side).forEach { row in
                    ((reach.left - area.left) / side...(reach.right - 1 - area.left) / side).forEach { column in body(row * columns + column) }
                }
            }
            var offsets = [Int32](repeating: 0, count: tiles + 1)
            for reach in reaches { each(reach) { offsets[$0 + 1] += 1 } }
            (0..<tiles).forEach { tile in offsets[tile + 1] += offsets[tile] }
            var next = offsets
            var numbers = [Int32](repeating: 0, count: Int(offsets[tiles]))
            for (number, reach) in reaches.enumerated() {
                each(reach) { tile in
                    numbers[Int(next[tile])] = Int32(number)
                    next[tile] += 1
                }
            }
            var staging = Staging(canvas, area, state.mask, side: side)
            staging.linear = SIMD4(Float(inverse[0, 0]), Float(inverse[0, 1]), Float(inverse[1, 0]), Float(inverse[1, 1]))
            let listed = Listed(rows: try buffer(rows), offsets: try buffer(offsets), numbers: try buffer(numbers))
            try Self.dispatch(encoding(), held == nil, gpu.lit, area.width, area.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                listed.bind(encoder, from: 2)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 5)
            }
            retire(listed)
        }

        /// A step of an effect that reads its sheet elsewhere, over a box.
        mutating func warped(
            _ step: Picture.Renderer.CPU.Step,
            _ effect: Picture.Effect,
            _ sheet: Picture.Renderer.Metal.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            guard box.area > 0 else { return try canvas(box) }
            guard let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { throw .unsupported }
            var kind = SIMD4<Int32>.zero
            var values = [SIMD4<Float>](repeating: .zero, count: 7)
            func raster(_ point: Picture.Plane.Point<2>) -> SIMD2<Float> {
                SIMD2(
                    Float(transform[0, 0] * point[0] + transform[0, 1] * point[1] + transform[0, 2]),
                    Float(transform[1, 0] * point[0] + transform[1, 1] * point[1] + transform[1, 2])
                )
            }
            func linear(_ offset: Vector<2, Double>) -> SIMD2<Float> {
                SIMD2(Float(transform[0, 0] * offset[0] + transform[0, 1] * offset[1]), Float(transform[1, 0] * offset[0] + transform[1, 1] * offset[1]))
            }
            func maps(about centre: Picture.Plane.Point<2>) {
                let middle = raster(centre)
                values[0] = SIMD4(Float(inverse[0, 0]), Float(inverse[0, 1]), Float(inverse[0, 2] - centre[0]), 0)
                values[1] = SIMD4(Float(inverse[1, 0]), Float(inverse[1, 1]), Float(inverse[1, 2] - centre[1]), 0)
                values[2] = SIMD4(Float(transform[0, 0]), Float(transform[0, 1]), middle.x, 0)
                values[3] = SIMD4(Float(transform[1, 0]), Float(transform[1, 1]), middle.y, 0)
            }
            switch effect {
            case .chromatic(let chromatic):
                values[0] = SIMD4(lowHalf: linear(chromatic.red), highHalf: linear(chromatic.green))
                values[1] = SIMD4(lowHalf: linear(chromatic.blue), highHalf: .zero)

            case .zoom(let zoom):
                let ratio = Picture.Renderer.CPU.Step.ratio(of: zoom)
                let middle = raster(zoom.center)
                if case .blend(_, let weights) = step {
                    kind = SIMD4(2, Int32(weights.count), 0, 0)
                    values[0] = SIMD4(middle.x, middle.y, Float(ratio ?? 1), 0)
                } else {
                    kind.x = 1
                    values[0] = SIMD4(middle.x, middle.y, Float(ratio.map { 1 - $0 } ?? zoom.amount), 0)
                }

            case .swirl(let swirl):
                kind.x = 3
                maps(about: swirl.center)
                values[4] = SIMD4(Float(swirl.radius), Float(swirl.angle.underlying), 0, 0)

            case .kaleidoscope(let kaleidoscope):
                kind = SIMD4(step.tones ? 5 : 4, kaleidoscope.spokes == nil ? 0 : 1, 0, 0)
                maps(about: kaleidoscope.center)
                values[4] = SIMD4(
                    Float(kaleidoscope.rotation.underlying),
                    Float(Int(clamping: kaleidoscope.segments)),
                    Float(1 / abs(transform.linear.determinant).squareRoot()),
                    Float(kaleidoscope.seam?.width ?? 0)
                )
                if let spokes = kaleidoscope.spokes { values[5] = Self.lanes(spokes.pixel) }
                if let seam = kaleidoscope.seam, seam.width > 0 {
                    kind.z = 1
                    values[6] = Self.lanes(seam.color.pixel)
                }

            case .blur, .threshold, .grain, .displacement, .pixelation:
                throw .unsupported
            }
            let result = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            var sheetBox = sheet.corners
            var resultBox = result.corners
            let given = try buffer(values)
            try Self.dispatch(encoding(), held == nil, gpu.warped, box.width, box.height) { encoder in
                encoder.setBuffer(sheet.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 1)
                encoder.setBuffer(result.buffer, offset: 0, index: 2)
                unsafe encoder.setBytes(&resultBox, length: 16, index: 3)
                unsafe encoder.setBytes(&kind, length: 16, index: 4)
                encoder.setBuffer(given, offset: 0, index: 5)
            }
            retire(given)
            return result
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// Draws a pane: its shadows, then its glass over the picture as it stood before them, every ray traced on
        /// the GPU.
        mutating func draw(
            _ pane: Picture.Glass.Pane,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            guard let paned = Picture.Renderer.CPU.Paned(pane, state.cpu, in: canvas.box) else { return }
            let transform = state.cpu.transform
            var staging = Staging(canvas, paned.outer, state.mask, side: Picture.Renderer.CPU.Staged.side)
            staging.linear = SIMD4(Float(transform[0, 0]), Float(transform[0, 1]), Float(transform[1, 0]), Float(transform[1, 1]))
            staging.light(state.cpu.studio)
            let before = paned.inside.area > 0 ? try seen(over: paned.inside.expanded(paned.spread + 16, paned.spread + 16), on: canvas, beneath: beneath) : nil
            let region = try buffer(paned.region)
            var placed = Placed(across: paned.across, down: paned.down, shape: paned.shape, counts: SIMD4(Int32(clamping: paned.steps), 0, 0, 0))
            for shadow in pane.shadows where shadow.color.alpha > 0 {
                var color = Self.lanes(shadow.color.with(alpha: 1).pixel)
                var cast = SIMD4<Float>(shadow.color.alpha, Float(shadow.softness), Float(shadow.offset[0]), Float(shadow.offset[1]))
                try Self.dispatch(encoding(), held == nil, gpu.paneShadowed, paned.outer.width, paned.outer.height) { encoder in
                    encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                    unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                    encoder.setBuffer(region, offset: 0, index: 2)
                    unsafe encoder.setBytes(&placed, length: MemoryLayout<Placed>.stride, index: 3)
                    unsafe encoder.setBytes(&color, length: 16, index: 4)
                    unsafe encoder.setBytes(&cast, length: 16, index: 5)
                    encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 6)
                }
            }
            guard let before else {
                retire(region)
                return
            }
            staging.beforeBox = before.corners
            let (sheet, level) = try frost(before, over: paned.inside.expanded(paned.margin, paned.margin).intersection(before.box), deviation: paned.deviation)
            let spectra = Picture.Renderer.CPU.Staged.spectra
            let model = try buffer(paned.model)
            let indices = try buffer(paned.indices)
            let weights = try buffer(spectra.weights)
            let places = try buffer(spectra.places)
            let lamps = try buffer(Self.lights(state.cpu.studio))
            let levels = try buffer([level])
            var visit = Picture.Renderer.Metal.Canvas.corners(paned.inside)
            try Self.dispatch(encoding(), held == nil, gpu.paneGlazed, paned.inside.width, paned.inside.height, group: (8, 8)) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&staging, length: Staging.bytes, index: 1)
                encoder.setBuffer(region, offset: 0, index: 2)
                unsafe encoder.setBytes(&placed, length: MemoryLayout<Placed>.stride, index: 3)
                for (index, buffer) in [model, indices, weights, places, lamps].enumerated() {
                    encoder.setBuffer(buffer, offset: 0, index: 4 + index)
                }
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 9)
                encoder.setBuffer(before.buffer, offset: 0, index: 10)
                encoder.setBuffer(sheet, offset: 0, index: 11)
                encoder.setBuffer(levels, offset: 0, index: 12)
                unsafe encoder.setBytes(&visit, length: 16, index: 13)
            }
            for buffer in [region, model, indices, weights, places, lamps, levels, before.buffer] { retire(buffer) }
            if sheet !== before.buffer { retire(sheet) }
        }
    }
#endif
