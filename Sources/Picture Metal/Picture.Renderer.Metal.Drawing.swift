#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// One picture being drawn into a context: the commands encoded for the GPU so far, sent when the CPU
        /// must read what they make, and everything the context keeps between pictures, lent to it while it
        /// draws and given back by `finish()`.
        struct Drawing: ~Copyable {
            let setup: Setup
            let empty: any MTLBuffer
            /// Told the number of each set of commands sent without waiting, once the GPU has finished them.
            let done: @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
            var stores: Stores

            /// The queue every command of this picture goes to, in order.
            let queue: any MTLCommandQueue
            var commands: any MTLCommandBuffer
            var encoder: (any MTLComputeCommandEncoder)?

            /// Buffers whose last use is among the commands encoded so far, given back to the pool once they finish.
            var retiring: [any MTLBuffer] = []

            /// Buffers only the GPU writes, retired among the commands encoded so far, by size: taken again by a
            /// later command of the same picture, which the GPU runs after every earlier one, and otherwise given
            /// back to the pool once the commands finish.
            var spare: [Int: [any MTLBuffer]] = [:]

            /// The buffers the CPU filled while encoding, which a later command may not take again before the
            /// commands that read them finish.
            var filled: Set<ObjectIdentifier> = []

            /// The buffers retired since they were last taken, so that a buffer given up twice, such as a blur's
            /// source that a single-tap pass hands back as its result, is given up once.
            var retired: Set<ObjectIdentifier> = []

            /// While shapes' coverages are encoded side by side, the buffers they give up: held until the barrier
            /// after them, so that no coverage takes a buffer another running beside it still uses. Nil otherwise.
            var held: [any MTLBuffer]?

            /// Layers' sheets drawn among the commands encoded so far, kept once they finish.
            var drawnSheets: [(key: Sheets.Key, kept: Sheets.Kept)] = []

            /// Whether drawing has read the canvases beneath, as a pane or a scene left to the CPU does, since a
            /// sheet that did is not kept.
            var readBeneath = false

            /// Whether this drawing draws parts of pictures to be put in the store.
            var resolving = false

            /// The parts' sheets drawn among this drawing's commands.
            var drawnImages: [(key: Images.Key, sheet: Picture.Renderer.Metal.Canvas)] = []

            /// The ends of the commands that draw the parts this drawing reads: its own are sent once all of them
            /// are told, so the parts drawn by them are safe to read.
            var after: [Picture.Renderer.Metal.Finish] = []

            /// The kept parts' sheets the commands encoded so far read, by the number they are held under, counted
            /// as finished with once the commands are.
            var reading: [Int] = []

            init(
                _ setup: Setup,
                _ empty: any MTLBuffer,
                stores: consuming Stores,
                on queue: any MTLCommandQueue,
                _ commands: any MTLCommandBuffer,
                done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
            ) {
                self.setup = setup
                self.empty = empty
                self.done = done
                self.stores = stores
                self.queue = queue
                self.commands = commands
            }
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        var gpu: Picture.Renderer.Metal.Device { setup.gpu }

        /// Tells why a part of the picture is left to the CPU.
        mutating func report(_ fallback: Picture.Renderer.Metal.Fallback) {
            stores.left.append(fallback)
        }

        /// Gives back what the context keeps, once the picture's commands are sent or it has failed.
        consuming func finish() -> Picture.Renderer.Metal.Stores {
            stores
        }

        /// Lets go of the commands encoded and not sent, after a failure: the kept sheets they read are counted
        /// as no longer read, and their buffers are dropped.
        mutating func abandon() {
            encoder?.endEncoding()
            encoder = nil
            stores.finished(reading: reading)
            reading = []
            drawnSheets = []
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// The encoder of the commands, opened when the first is encoded after a send. Its commands may run side by
        /// side, so each is followed by a barrier, but for shapes' coverages encoded together. While kernels are
        /// timed, the commands so far are sent and waited for before each new kernel, so each runs alone.
        mutating func encoding() throws(Picture.Renderer.Error) -> any MTLComputeCommandEncoder {
            if setup.timing != nil, held == nil, encoder?.label != nil { try flush() }
            if let encoder { return encoder }
            guard let made = commands.makeComputeCommandEncoder(dispatchType: .concurrent) else {
                throw .device(.init("makeComputeCommandEncoder(dispatchType: .concurrent)"))
            }
            encoder = made
            return made
        }

        /// Sends the commands encoded so far without waiting, at once or, where they read parts others draw, as soon
        /// as those have ended, and gives back their number and their end. Commands whose parts failed are never
        /// sent: they end with the parts' failure. At their end `done` is told their number, unless `waited` says
        /// their sender waits for them itself. A picture's commands go in one send, at its end,
        /// unless a part left to the CPU must read what they make first.
        @discardableResult
        mutating func commit(
            waited: Bool = false
        ) throws(Picture.Renderer.Error) -> (flight: UInt64, finish: Picture.Renderer.Metal.Finish) {
            if !resolving {
                for (_, sheet) in drawnImages { retire(sheet.buffer) }
                drawnImages = []
            }
            if let timing = setup.timing, let kernel = encoder?.label { timing.record(kernel, of: commands) }
            encoder?.endEncoding()
            encoder = nil
            var returning = retiring
            for buffers in spare.values { returning += buffers }
            retiring = []
            spare = [:]
            filled = []
            retired = []
            let number = stores.next
            stores.next += 1
            let sent = commands
            let finish = Picture.Renderer.Metal.Finish()
            stores.flights[number] = Picture.Renderer.Metal.Stores.Flight(
                finish: finish,
                returning: returning,
                reading: reading,
                drawn: drawnSheets
            )
            drawnSheets = []
            reading = []
            let done = waited ? nil : done
            let ended: @Sendable (Picture.Renderer.Error.Device?) -> Void = { failure in
                if finish.end(failure) { done?(number, failure) }
            }
            sent.addCompletedHandler { commands in ended(Shader.Metal.Failure(commands).map(Picture.Renderer.Error.Device.init)) }
            // SAFETY: Nothing else touches the commands between here and their being sent: the drawing takes new ones.
            nonisolated(unsafe) let held = sent
            Picture.Renderer.Metal.Finish.all(after) { failure in
                if let failure { ended(failure) } else { unsafe held.commit() }
            }
            guard let next = queue.makeCommandBuffer() else { throw .device(.init("makeCommandBuffer()")) }
            commands = next
            return (number, finish)
        }

        /// Sends the commands encoded so far and waits for the GPU to finish them, on the calling thread.
        mutating func flush() throws(Picture.Renderer.Error) {
            let sent = try commit(waited: true)
            let failure = sent.finish.wait()
            _ = stores.land(sent.flight, failure: failure)
            if let failure { throw .device(failure) }
        }

        /// Gives up a buffer whose last use is among the commands encoded so far: one only the GPU writes is taken
        /// again by a later command, one the CPU filled goes back to the pool once the commands finish.
        mutating func retire(_ buffer: any MTLBuffer) {
            if held != nil {
                held?.append(buffer)
                return
            }
            guard buffer !== empty, retired.insert(ObjectIdentifier(buffer)).inserted else { return }
            if filled.remove(ObjectIdentifier(buffer)) != nil {
                retiring.append(buffer)
            } else {
                spare[buffer.length, default: []].append(buffer)
            }
        }

        /// A buffer of some bytes, at least sixteen, for the GPU to write: one retired earlier in this picture
        /// where there is one it fits, else from the pool.
        mutating func buffer(_ length: Int) throws(Picture.Renderer.Error) -> any MTLBuffer {
            let size = Int(bitPattern: Shader.Metal.Pool.size(Cardinal(UInt(length))))
            if let fitting = spare[size] == nil ? Shader.Metal.Pool.fitting(Cardinal(UInt(size)), among: spare.keys.lazy.map { Cardinal(UInt($0)) }).map({ Int(bitPattern: $0) }) : size,
                let reused = spare[fitting]?.popLast()
            {
                if spare[fitting]?.isEmpty == true { spare[fitting] = nil }
                retired.remove(ObjectIdentifier(reused))
                return reused
            }
            return try fresh(size)
        }

        /// A buffer that holds a size, no command encoded so far uses: from the pool where it has one, else made.
        mutating func fresh(_ size: Int) throws(Picture.Renderer.Error) -> any MTLBuffer {
            if let kept = stores.pool.take(Cardinal(UInt(size))) { return kept.buffer }
            guard let buffer = gpu.device.makeBuffer(length: size, options: .storageModeShared) else {
                throw .device(.init("makeBuffer(length: \(size))"))
            }
            return buffer
        }

        /// A buffer holding a copy of some values, filled by the CPU now.
        mutating func buffer<Value>(_ values: [Value]) throws(Picture.Renderer.Error) -> any MTLBuffer {
            let made = try fresh(Int(bitPattern: Shader.Metal.Pool.size(Cardinal(UInt(values.count * MemoryLayout<Value>.stride)))))
            filled.insert(ObjectIdentifier(made))
            values.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress, unsafe !bytes.isEmpty else { return }
                unsafe made.contents().copyMemory(from: base, byteCount: bytes.count)
            }
            return made
        }

        /// A transparent canvas over a box.
        mutating func canvas(_ box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let canvas = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            try copy(into: canvas, from: nil)
            return canvas
        }

        /// A canvas over a box holding another's pixels where the boxes overlap and transparent pixels elsewhere,
        /// written once rather than cleared first.
        mutating func copied(_ box: Picture.Renderer.CPU.Box, from source: Picture.Renderer.Metal.Canvas) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let canvas = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            try copy(into: canvas, from: source)
            return canvas
        }

        /// A canvas holding a copy of a CPU canvas's pixels.
        mutating func canvas(_ canvas: Picture.Renderer.CPU.Canvas) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            Picture.Renderer.Metal.Canvas(box: canvas.box, buffer: try buffer(canvas.pixels.map(Picture.Renderer.Metal.Canvas.stored)))
        }

        /// Encodes one kernel over a grid on an encoder, followed by a barrier where `barrier` says so; nothing for
        /// an empty grid. Its caller opens the encoder first, so that `bind` may read the drawing.
        static func dispatch(
            _ encoder: any MTLComputeCommandEncoder,
            _ barrier: Bool,
            _ kernel: Shader.Metal.Kernel,
            _ width: Int,
            _ height: Int,
            group: (width: Int, height: Int)? = nil,
            _ bind: (any MTLComputeCommandEncoder) -> Void
        ) {
            kernel.dispatch(on: encoder, barrier: barrier ? .after : .none, width: Cardinal(UInt(width)), height: Cardinal(UInt(height)), group: group, bind)
        }

        /// Fills a canvas with another's pixels where the boxes overlap, and with transparent pixels elsewhere,
        /// or everywhere without another.
        mutating func copy(into target: Picture.Renderer.Metal.Canvas, from source: Picture.Renderer.Metal.Canvas?) throws(Picture.Renderer.Error) {
            var targetBox = target.corners
            var sourceBox = source?.corners ?? .zero
            try Self.dispatch(encoding(), held == nil, gpu.copy, target.box.width, target.box.height) { encoder in
                encoder.setBuffer(target.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&targetBox, length: 16, index: 1)
                encoder.setBuffer(source?.buffer ?? empty, offset: 0, index: 2)
                unsafe encoder.setBytes(&sourceBox, length: 16, index: 3)
            }
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// A canvas over a box with every pixel one pixel, filled on the GPU.
        mutating func flooded(_ box: Picture.Renderer.CPU.Box, with pixel: Picture.Pixel) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let canvas = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            var lanes = Self.lanes(pixel)
            var count = Int32(clamping: box.area)
            try Self.dispatch(encoding(), held == nil, gpu.flood, box.area, 1) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&lanes, length: 16, index: 1)
                unsafe encoder.setBytes(&count, length: 4, index: 2)
            }
            return canvas
        }

        /// Writes a canvas's pixels, encoded as `Pixel.BGRA.init(_:)` encodes each, into the top left of
        /// an 8-bit BGRA texture.
        mutating func present(_ canvas: Picture.Renderer.Metal.Canvas, into texture: any MTLTexture) throws(Picture.Renderer.Error) {
            var size = SIMD2<Int32>(Int32(clamping: canvas.box.width), Int32(clamping: canvas.box.height))
            try Self.dispatch(encoding(), held == nil, gpu.present, canvas.box.width, canvas.box.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                gpu.bounds.withUnsafeBytes { bytes in
                    guard let base = bytes.baseAddress else { return }
                    unsafe encoder.setBytes(base, length: bytes.count, index: 1)
                }
                unsafe encoder.setBytes(&size, length: 8, index: 2)
                encoder.setTexture(texture, index: 0)
            }
        }

        /// Encodes a canvas's pixels on the GPU, as `Pixel.BGRA.init(_:)` encodes each.
        mutating func encoded(_ canvas: Picture.Renderer.Metal.Canvas) throws(Picture.Renderer.Error) -> Encoded {
            guard MemoryLayout<Pixel::Pixel.BGRA>.size == 4, MemoryLayout<Pixel::Pixel.BGRA>.stride == 4 else { throw .unsupported }
            let target = try buffer(canvas.box.area * 4)
            var count = Int32(clamping: canvas.box.area)
            try Self.dispatch(encoding(), held == nil, gpu.encode, canvas.box.area, 1) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                encoder.setBuffer(target, offset: 0, index: 1)
                gpu.bounds.withUnsafeBytes { bytes in
                    guard let base = bytes.baseAddress else { return }
                    unsafe encoder.setBytes(base, length: bytes.count, index: 2)
                }
                unsafe encoder.setBytes(&count, length: 4, index: 3)
            }
            return Encoded(buffer: target)
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// Draws a picture on a canvas, with the canvases beneath it nearest first: its plan is made, with its
        /// layers left whole, and run. A layer's content is planned when the layer is opened, so a layer whose
        /// sheet is kept is never planned.
        mutating func draw(
            _ picture: Picture,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            let plan = try Picture.Renderer.Plan(
                picture,
                transform: state.cpu.transform,
                studio: state.cpu.studio,
                over: canvas.box,
                given: state.cpu.mask?.box,
                whole: true
            )
            try run(plan, plan.commands.indices, on: canvas, state, beneath: beneath)
        }

        /// Runs a span of the commands of a plan whose layers are left whole, on a canvas: shapes that follow one another in one state are
        /// covered together and drawn in one run, a clip's mask is made when it begins and given up when it ends,
        /// and what the GPU does not draw is left to the renderer in pure Swift.
        mutating func run(
            _ plan: Picture.Renderer.Plan,
            _ span: Range<Int>,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ given: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            var masks = [(cpu: Picture.Renderer.CPU.Mask, gpu: Mask)?](repeating: nil, count: plan.clips.count)
            func state(_ index: Int) -> State {
                let state = plan.states[index]
                var cpu = Picture.Renderer.CPU.State(transform: state.transform, mask: nil, studio: state.studio)
                switch state.clip {
                case .none:
                    return State(cpu: cpu, mask: nil)

                case .given:
                    cpu.mask = given.cpu.mask
                    return State(cpu: cpu, mask: given.mask)

                case .clip(let clip):
                    cpu.mask = masks[clip]?.cpu
                    return State(cpu: cpu, mask: masks[clip]?.gpu)
                }
            }
            var place = span.lowerBound
            while place < span.upperBound {
                let command = plan.commands[place]
                place += 1
                switch command {
                case .shape(let shape, _, let index):
                    let state = state(index)
                    if let fallback = Picture.Renderer.Metal.Fallback(.shape(shape)) {
                        try self.fallback(.shape(shape), fallback, on: canvas, state, beneath: beneath)
                        continue
                    }
                    var shapes = [Picture.Element.shape(shape)]
                    while place < span.upperBound, case .shape(let next, _, index) = plan.commands[place], Picture.Renderer.Metal.Fallback(.shape(next)) == nil {
                        shapes.append(.shape(next))
                        place += 1
                    }
                    let covered = try covered(shapes, on: canvas, state)
                    let run = shapes.indices.flatMap { covered[$0] ?? [] }
                    if !run.isEmpty { try draw(run, on: canvas, state) }

                case .sprites(let sprites, _, let index):
                    let state = state(index)
                    if let fallback = Picture.Renderer.Metal.Fallback(.sprites(sprites)) {
                        try self.fallback(.sprites(sprites), fallback, on: canvas, state, beneath: beneath)
                    } else {
                        try draw(sprites, on: canvas, state)
                    }

                case .scene(let scene, _, let index):
                    let state = state(index)
                    if let fallback = Picture.Renderer.Metal.Fallback(.scene(scene)) {
                        try self.fallback(.scene(scene), fallback, on: canvas, state, beneath: beneath)
                    } else {
                        try draw(scene, on: canvas, state, beneath: beneath)
                    }

                case .pane(let pane, _, let index):
                    let state = state(index)
                    if let fallback = Picture.Renderer.Metal.Fallback(.pane(pane)) {
                        try self.fallback(.pane(pane), fallback, on: canvas, state, beneath: beneath)
                    } else {
                        try draw(pane, on: canvas, state, beneath: beneath)
                    }

                case .layer(let layer, _, let index):
                    try draw(layer, on: canvas, state(index), beneath: beneath)

                case .clip(let index):
                    let clip = plan.clips[index]
                    let outer: Picture.Renderer.CPU.Mask? =
                        switch clip.outer {
                        case .none: nil
                        case .given: given.cpu.mask
                        case .clip(let outer): masks[outer]?.cpu
                        }
                    let made = try Picture.Renderer.CPU.Mask(clip, within: outer)
                    masks[index] = (made, Mask(box: made.box, buffer: try buffer(made.values)))

                case .unclip(let index):
                    if let mask = masks[index] { retire(mask.gpu.buffer) }
                    masks[index] = nil

                case .open, .step, .composite:
                    throw .unsupported
                }
            }
        }

        /// Draws one element with the renderer in pure Swift on the canvas's pixels, and tells why.
        mutating func fallback(
            _ element: Picture.Element,
            _ reason: Picture.Renderer.Metal.Fallback,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) {
            report(reason)
            if reason == .pane || reason == .scene { readBeneath = true }
            try flush()
            var cpu = Picture.Renderer.CPU.Canvas(box: canvas.box, pixels: canvas.pixels)
            var inner = state.cpu
            inner.beneath = reason == .pane || reason == .scene ? beneath.map { Picture.Renderer.CPU.Canvas(box: $0.box, pixels: $0.pixels) } : []
            try cpu.draw(Picture([element]), inner)
            canvas.write(cpu.pixels)
        }

        /// What one shape's paints put down, and the outlines worked out for it that were not kept.
        typealias Worked = (covered: [Covered], made: [(key: Picture.Renderer.Metal.Outlines.Key, outline: Picture.Renderer.Metal.Outlines.Outline)])

        /// The coverage of every shape among some elements drawn on a canvas, by the shape's place among them,
        /// worked out side by side on at most the context's `threads` tasks of the cooperative pool: a fill's path
        /// flattened in raster space and a stroke's pieces made of its flattened path, as edges whose coverage the
        /// GPU works out. A stroke the edges leave to the CPU has its outline and coverage worked out exactly as
        /// the renderer in pure Swift works them out. Each shape's outlines are looked up in the store first, and
        /// what the tasks make is kept, in the order of the elements. The first failure, in that order, is thrown.
        mutating func covered(_ elements: [Picture.Element], on canvas: Picture.Renderer.Metal.Canvas, _ state: State) throws(Picture.Renderer.Error) -> [Int: [Covered]] {
            let shapes: [(index: Int, shape: Picture.Shape)] = elements.enumerated().compactMap { index, element in
                guard case .shape(let shape) = element, Picture.Renderer.Metal.Fallback(element) == nil else { return nil }
                return (index, shape)
            }
            guard !shapes.isEmpty else { return [:] }
            let transform = state.cpu.transform
            let reach = state.cpu.reach(in: canvas.box)
            let invertible = state.cpu.inverse != nil
            var work: [Shaped] = []
            for (place, (_, shape)) in shapes.enumerated() {
                let keys = invertible ? Self.keys(shape, transform, reach) : Picture.Renderer.Metal.Outlines.Keys()
                work.append(Shaped(place: place, shape: shape, keys: keys, found: stores.found(keys)))
            }
            var covered: [Int: [Covered]] = [:]
            for (place, (index, _)) in shapes.enumerated() {
                let item = work[place]
                let worked = try Self.covered(item.shape, transform, reach, item.keys, item.found)
                stores.outlines.keep(worked.made)
                covered[index] = worked.covered
            }
            return covered
        }

        /// What one shape's fill and then its stroke put down within a reach of raster space, its outlines looked
        /// up in the store and what is made kept there.
        mutating func covered(_ shape: Picture.Shape, _ cpu: Picture.Renderer.CPU.State, _ reach: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> [Covered] {
            let keys = cpu.inverse != nil ? Self.keys(shape, cpu.transform, reach) : Picture.Renderer.Metal.Outlines.Keys()
            let worked = try Self.covered(shape, cpu.transform, reach, keys, stores.found(keys))
            stores.outlines.keep(worked.made)
            return worked.covered
        }

        /// The keys a shape's outlines are kept under, drawn under a transform within a reach of raster space.
        static func keys(_ shape: Picture.Shape, _ transform: Picture.Transform, _ reach: Picture.Renderer.CPU.Box) -> Picture.Renderer.Metal.Outlines.Keys {
            var keys = Picture.Renderer.Metal.Outlines.Keys()
            let hashed = Picture.Renderer.Metal.Outlines.fingerprint(shape.path)
            if let fill = shape.fill {
                let evenOdd = fill.rule == .evenodd
                keys.fill = Picture.Renderer.Metal.Outlines.Key(
                    path: shape.path,
                    hashed: hashed,
                    transform: transform,
                    evenOdd: evenOdd,
                    pen: nil,
                    tolerance: 0,
                    reach: reach
                )
                keys.rings = Picture.Renderer.Metal.Outlines.Key(
                    path: shape.path,
                    hashed: hashed,
                    transform: transform,
                    evenOdd: evenOdd,
                    pen: nil,
                    tolerance: 0
                )
            }
            if let stroke = shape.stroke {
                let tolerance = Picture.Renderer.Edges.tolerance(transform)
                keys.stroke = Picture.Renderer.Metal.Outlines.Key(
                    path: shape.path,
                    hashed: hashed,
                    transform: transform,
                    evenOdd: false,
                    pen: stroke.pen,
                    tolerance: tolerance,
                    reach: reach
                )
                keys.pieces = Picture.Renderer.Metal.Outlines.Key(
                    path: shape.path,
                    hashed: hashed,
                    transform: nil,
                    evenOdd: false,
                    pen: stroke.pen,
                    tolerance: tolerance
                )
            }
            return keys
        }

        /// What a shape's fill and then its stroke put down within a reach of raster space, under a transform,
        /// from the outlines found under its keys, with the outlines it had to make.
        static func covered(
            _ shape: Picture.Shape,
            _ transform: Picture.Transform,
            _ reach: Picture.Renderer.CPU.Box,
            _ keys: Picture.Renderer.Metal.Outlines.Keys,
            _ found: Picture.Renderer.Metal.Outlines.Found
        ) throws(Picture.Renderer.Error) -> Worked {
            let cpu = Picture.Renderer.CPU.State(transform: transform, mask: nil)
            guard cpu.inverse != nil else {
                _ = try Picture.Renderer.CPU.Canvas.paints(of: shape, cpu)
                return ([], [])
            }
            var known = found
            var made: [(key: Picture.Renderer.Metal.Outlines.Key, outline: Picture.Renderer.Metal.Outlines.Outline)] = []
            func outline(
                _ key: Picture.Renderer.Metal.Outlines.Key?,
                _ slot: WritableKeyPath<Picture.Renderer.Metal.Outlines.Found, Picture.Renderer.Metal.Outlines.Outline?>,
                _ make: () throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Outlines.Outline
            ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Outlines.Outline {
                guard let key else { return try make() }
                if let kept = known[keyPath: slot] { return kept }
                let outline = try make()
                known[keyPath: slot] = outline
                made.append((key, outline))
                return outline
            }
            var covered: [Covered] = []
            if let fill = shape.fill {
                let evenOdd = fill.rule == .evenodd
                let kept = try outline(keys.fill, \.fill) { () throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Outlines.Outline in
                    let path = shape.path.transformed(by: transform)
                    let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach)
                    guard area.area > 0 else { return .bare }
                    let outline = try outline(keys.rings, \.rings) { () throws(Picture.Renderer.Error) in .rings(try Picture.Renderer.Edges.filling(path)) }
                    guard case .rings(let rings) = outline else { return .bare }
                    return .edges(area, Picture.Renderer.Edges(rings, evenOdd: evenOdd, in: area).binned(rows: area.height))
                }
                if case .edges(let area, let edges) = kept {
                    covered.append(Covered(paint: fill.paint, area: area, coverage: .edges(edges)))
                }
            }
            if let stroke = shape.stroke {
                let tolerance = Picture.Renderer.Edges.tolerance(transform)
                let kept = try outline(keys.stroke, \.stroke) { () throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Outlines.Outline in
                    let outer = Picture.Renderer.CPU.Canvas.bounds(of: .shape(Picture.Shape(shape.path, stroke: stroke)), transform)
                    let outline = try outline(keys.pieces, \.pieces) { () throws(Picture.Renderer.Error) in
                        try Picture.Renderer.Edges.stroking(shape.path, with: stroke.pen, tolerance: tolerance).map { .rings($0) } ?? .left
                    }
                    guard let outer, case .rings(let rings) = outline else { return .left }
                    let area = outer.intersection(reach)
                    guard area.area > 0 else { return .bare }
                    return .edges(area, Picture.Renderer.Edges(rings, under: transform, evenOdd: false, in: area).binned(rows: area.height))
                }
                switch kept {
                case .edges(let area, let edges):
                    covered.append(Covered(paint: stroke.paint, area: area, coverage: .edges(edges)))

                case .left:
                    let paints = try Picture.Renderer.CPU.Canvas.paints(of: Picture.Shape(shape.path, stroke: stroke), cpu)
                    for (path, rule, paint) in paints {
                        let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach)
                        guard area.area > 0 else { continue }
                        covered.append(Covered(paint: paint, area: area, coverage: .computed(try Picture.Renderer.CPU.Canvas.coverage(of: path, rule: rule, in: area))))
                    }

                case .rings, .bare:
                    break
                }
            }
            return (covered, made)
        }

        /// Draws shapes' fills and then their strokes in order, each covering the canvas by the share of each pixel
        /// inside it. Their coverages, which read nothing drawn, are worked out side by side first, then painted
        /// one after another.
        mutating func draw(_ covered: [Covered], on canvas: Picture.Renderer.Metal.Canvas, _ state: State) throws(Picture.Renderer.Error) {
            var start = covered.startIndex
            var pixels = 0
            for index in covered.indices {
                pixels += covered[index].area.area
                if pixels > Self.side, index + 1 < covered.endIndex {
                    try draw(together: covered[start...index], on: canvas, state)
                    start = index + 1
                    pixels = 0
                }
            }
            try draw(together: covered[start...], on: canvas, state)
        }

        /// How many pixels of coverage are worked out side by side at most, so that their buffers stay few.
        static var side: Int { 1 << 22 }

        mutating func draw(together covered: ArraySlice<Covered>, on canvas: Picture.Renderer.Metal.Canvas, _ state: State) throws(Picture.Renderer.Error) {
            guard !covered.isEmpty, let inverse = state.cpu.inverse else { return }
            var coverages: [(paint: Covered, coverage: any MTLBuffer)] = []
            held = []
            do throws(Picture.Renderer.Error) {
                for paint in covered {
                    switch paint.coverage {
                    case .computed(let shares):
                        report(.outline)
                        coverages.append((paint, try buffer(shares)))

                    case .edges(let edges):
                        guard !edges.ends.isEmpty else { continue }
                        coverages.append((paint, try self.coverage(edges, over: paint.area)))
                    }
                }
            } catch {
                held = nil
                throw error
            }
            let released = held ?? []
            held = nil
            if encoder != nil, !coverages.isEmpty { encoder?.memoryBarrier(scope: [.buffers, .textures]) }
            for buffer in released { retire(buffer) }
            for (paint, coverage) in coverages {
                if case .image(let image) = paint.paint {
                    try self.paint(image, coverage, paint.area, inverse, on: canvas, state)
                } else {
                    try self.paint(paint.paint, coverage, paint.area, inverse, on: canvas, state)
                }
                retire(coverage)
            }
        }

        /// The share of each pixel of an area that edges cover, worked out on the GPU a row to a SIMD group.
        mutating func coverage(_ edges: Picture.Renderer.Edges, over area: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> any MTLBuffer {
            let expected = area.height + 1
            let edges = edges.offsets.count == expected ? edges : edges.binned(rows: area.height)
            let ends = try buffer(edges.ends)
            let offsets = try buffer(edges.offsets)
            let indices = try buffer(edges.indices)
            let sums = try buffer((area.width + 2) * area.height * 4)
            let coverage = try buffer(area.area * 4)
            var shape = SIMD4<Int32>(Int32(clamping: area.width), Int32(clamping: area.height), Int32(clamping: edges.ends.count), edges.evenOdd ? 1 : 0)
            try Self.dispatch(encoding(), held == nil, gpu.cover, gpu.cover.pipeline.threadExecutionWidth, area.height, group: (gpu.cover.pipeline.threadExecutionWidth, 1)) { encoder in
                encoder.setBuffer(ends, offset: 0, index: 0)
                unsafe encoder.setBytes(&shape, length: 16, index: 1)
                encoder.setBuffer(sums, offset: 0, index: 2)
                encoder.setBuffer(coverage, offset: 0, index: 3)
                encoder.setBuffer(offsets, offset: 0, index: 4)
                encoder.setBuffer(indices, offset: 0, index: 5)
            }
            retire(ends)
            retire(offsets)
            retire(indices)
            retire(sums)
            return coverage
        }

        /// Puts a paint over a canvas, at each pixel of an area by its coverage there.
        mutating func paint(
            _ paint: Picture.Paint,
            _ coverage: any MTLBuffer,
            _ area: Picture.Renderer.CPU.Box,
            _ inverse: Picture.Transform,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State
        ) throws(Picture.Renderer.Error) {
            var kind = SIMD4<Int32>(0, state.mask == nil ? 0 : 1, 0, 0)
            var color = SIMD4<Float>.zero
            var gradient = SIMD4<Float>.zero
            var ramp: Picture.Gradient.Ramp?
            let map = (xx: inverse[0, 0], xy: inverse[0, 1], x0: inverse[0, 2], yx: inverse[1, 0], yy: inverse[1, 1], y0: inverse[1, 2])
            switch paint {
            case .solid(let solid):
                color = Self.lanes(solid.pixel)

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
                    color = Self.lanes(made.pixel(at: Float(0.0)))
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
                    color = Self.lanes(made.pixel(at: Float(0.0)))
                }

            case .image:
                return
            }
            let stops = try ramp.map { ramp throws(Picture.Renderer.Error) in try self.stops(ramp) }
            kind[2] = Int32(stops?.count ?? 0)
            var canvasBox = canvas.corners
            var areaBox = Picture.Renderer.Metal.Canvas.corners(area)
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            try Self.dispatch(encoding(), held == nil, gpu.paint, area.width, area.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&areaBox, length: 16, index: 2)
                encoder.setBuffer(coverage, offset: 0, index: 3)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 4)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 5)
                unsafe encoder.setBytes(&kind, length: 16, index: 6)
                unsafe encoder.setBytes(&color, length: 16, index: 7)
                unsafe encoder.setBytes(&gradient, length: 16, index: 8)
                encoder.setBuffer(stops?.bounds ?? empty, offset: 0, index: 9)
                encoder.setBuffer(stops?.reciprocals ?? empty, offset: 0, index: 10)
                encoder.setBuffer(stops?.pixels ?? empty, offset: 0, index: 11)
            }
            if let stops {
                retire(stops.bounds)
                retire(stops.reciprocals)
                retire(stops.pixels)
            }
        }

        /// A ramp's stops as `Painter.Ramp` reads them: its bounds, one over each gap, and its pixels.
        mutating func stops(_ ramp: Picture.Gradient.Ramp) throws(Picture.Renderer.Error) -> (bounds: any MTLBuffer, reciprocals: any MTLBuffer, pixels: any MTLBuffer, count: Int) {
            (try buffer(ramp.bounds), try buffer(ramp.reciprocals), try buffer(ramp.pixels), ramp.pixels.count)
        }

        /// A pixel's red, green, blue and alpha.
        static func lanes(_ pixel: Picture.Pixel) -> SIMD4<Float> { pixel.lanes }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// The most children one resolve puts down: the kernel binds three buffers for each.
        static let children = 8

        /// Whether `stamped` puts a layer down without a sheet, so that a resolve would only add one.
        static func stamps(_ layer: Picture.Layer) -> Bool {
            guard layer.effects.isEmpty, layer.content.elements.count == 1, case .shape(let shape) = layer.content.elements[0],
                shape.stroke == nil, let fill = shape.fill, Picture.Renderer.Metal.Fallback(.shape(shape)) == nil
            else { return false }
            switch fill.paint {
            case .solid: return true
            case .image(let image): return Picture.Renderer.Metal.Images.part(image) != nil
            case .linear, .radial: return false
            }
        }

        /// The parts of a layer's content a resolve puts down, in order, through groups that do not clip; false
        /// when the content holds anything else, or a layer better put down another way: one `stamped` needs no
        /// sheet for, or one whose last effect its own composite samples.
        static func parts(
            _ picture: Picture,
            _ cpu: Picture.Renderer.CPU.State,
            in box: Picture.Renderer.CPU.Box,
            into parts: inout [Part]
        ) throws(Picture.Renderer.Error) -> Bool {
            for element in picture.elements {
                guard Picture.Renderer.Metal.Fallback(element) == nil, parts.count <= children else { return false }
                switch element {
                case .shape(let shape):
                    guard shape.stroke == nil, let fill = shape.fill, case .image(let image) = fill.paint, let inverse = cpu.inverse,
                        Picture.Renderer.Metal.Images.part(image) != nil, Picture.Renderer.Metal.Images.back(image, inverse) != nil
                    else { return false }
                    parts.append(.image(shape, cpu))

                case .group(let group):
                    guard group.clip == nil else { return false }
                    guard try Self.parts(group.content, try Picture.Renderer.CPU.Canvas.inner(group, cpu, in: box), in: box, into: &parts) else { return false }

                case .layer(let layer):
                    if Picture.Renderer.CPU.Sheet.idle(layer) { continue }
                    if case .displacement? = layer.effects.last { return false }
                    guard !stamps(layer) else { return false }
                    parts.append(.layer(layer, try fold(layer, under: cpu.transform), cpu))

                case .sprites, .scene, .pane:
                    return false
                }
            }
            return true
        }

        /// Puts a layer down without a sheet of its own, in one pass that puts its children's sheets one over
        /// another, applies the layer's grains and composites the result, pixel for pixel as the passes over its
        /// sheet would. False, with nothing put down, for a layer it does not take: one with effects other than
        /// grains at the end, one whose content is not two to `children` layers and images, or one whose children
        /// read the canvases beneath.
        mutating func resolved(
            _ layer: Picture.Layer,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            _ target: Picture.Renderer.CPU.Box,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) -> Bool {
            let transform = state.cpu.transform
            let own = try Self.fold(layer, under: transform) ?? Fold(inner: layer, veil: nil, grains: [])
            guard own.veil == nil, own.inner.effects.isEmpty else { return false }
            let cpu = Picture.Renderer.CPU.State(transform: transform, mask: nil, studio: state.cpu.studio)
            guard cpu.inverse != nil else { return false }
            var parts: [Part] = []
            guard try Self.parts(layer.content, cpu, in: target, into: &parts), parts.count >= 2, parts.count <= Self.children else { return false }
            let box = try Picture.Renderer.CPU.Sheet.boxes(own.inner, [], transform, target)[0]
            let visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(box) : target
            guard visit.area > 0 else { return true }

            var children: [Child] = []
            var sheets: [any MTLBuffer] = []
            var veils: [any MTLBuffer] = []
            var covers: [any MTLBuffer] = []
            var given: [any MTLBuffer] = []
            let before = readBeneath
            readBeneath = false
            for part in parts {
                switch part {
                case .layer(let inner, let fold, let cpu):
                    let within = State(cpu: cpu, mask: nil)
                    let fold = fold ?? Fold(inner: inner, veil: nil, grains: [])
                    let (sheet, _, kept) = try self.sheet(of: fold.inner, within, box, beneath: [canvas] + beneath, deferring: false)
                    if !kept { given.append(sheet.buffer) }
                    let keeps = Picture.Renderer.CPU.Sheet.keeps(inner)
                    let seen = keeps ? box.intersection(sheet.box) : box
                    guard seen.area > 0 else { continue }
                    var (child, veil, coverage) = try self.child(sheet, of: inner, fold, within, over: seen)
                    child.mode.w = keeps ? 1 : 0
                    if coverage !== empty { given.append(coverage) }
                    children.append(child)
                    sheets.append(sheet.buffer)
                    veils.append(veil)
                    covers.append(coverage)

                case .image(let shape, let cpu):
                    guard let fill = shape.fill, case .image(let image) = fill.paint, let (part, source) = Picture.Renderer.Metal.Images.part(image),
                        let inverse = cpu.inverse, let back = Picture.Renderer.Metal.Images.back(image, inverse)
                    else { throw .unsupported }
                    guard let covered = try self.covered(shape, cpu, cpu.reach(in: box)).first else { continue }
                    let coverage: any MTLBuffer
                    switch covered.coverage {
                    case .computed(let shares):
                        report(.outline)
                        coverage = try buffer(shares)

                    case .edges(let edges):
                        guard !edges.ends.isEmpty else { continue }
                        coverage = try self.coverage(edges, over: covered.area)
                    }
                    given.append(coverage)
                    let sheet = try self.sheet(of: part, source, under: cpu.studio)
                    var child = Child()
                    child.box = sheet.corners
                    child.mode = SIMD4(3, 0, 1, 1)
                    child.across = SIMD4(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0)
                    child.down = SIMD4(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0)
                    child.coverBox = Picture.Renderer.Metal.Canvas.corners(covered.area)
                    children.append(child)
                    sheets.append(sheet.buffer)
                    veils.append(empty)
                    covers.append(coverage)
                }
            }
            let read = readBeneath
            readBeneath = before || read
            if read {
                for buffer in given { retire(buffer) }
                return false
            }

            var parent = Child()
            parent.box = Picture.Renderer.Metal.Canvas.corners(box)
            parent.mode = SIMD4(Picture.Renderer.index(layer.operator), Picture.Renderer.index(layer.blend), 0, 0)
            parent.opacity = SIMD4(layer.opacity, 0, 0, 0)
            try parent.grain(own.grains, under: transform)
            var frame = Frame(
                canvasBox: canvas.corners,
                visit: Picture.Renderer.Metal.Canvas.corners(visit),
                maskBox: state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero,
                shape: SIMD4(Int32(children.count), state.mask == nil ? 0 : 1, 0, 0)
            )
            let unused = [any MTLBuffer](repeating: empty, count: Self.children - children.count)
            let bound = sheets + unused + veils + unused + covers + unused
            children += [Child](repeating: Child(), count: unused.count)
            try Self.dispatch(encoding(), held == nil, gpu.resolve, visit.width, visit.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 1)
                unsafe encoder.setBytes(&frame, length: MemoryLayout<Frame>.stride, index: 2)
                unsafe encoder.setBytes(&parent, length: MemoryLayout<Child>.stride, index: 3)
                unsafe encoder.setBytes(&children, length: MemoryLayout<Child>.stride * Self.children, index: 4)
                for (slot, buffer) in bound.enumerated() { encoder.setBuffer(buffer, offset: 0, index: 5 + slot) }
            }
            for buffer in given { retire(buffer) }
            return true
        }
    }
#endif
