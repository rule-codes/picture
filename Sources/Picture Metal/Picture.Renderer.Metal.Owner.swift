#if Metal && canImport(Metal)
    import Thread
    public import Metal
    public import Shader
    public import Shader_Metal
    public import Picture
    public import Picture_Drawing
    import Picture_CPU

    extension Picture.Renderer.Metal {
        public actor Owner {
            var context: Context
            let making = Picture.Drawing.Owner()
            var turns: (next: UInt64, serving: UInt64) = (0, 0)
            var waiting: [UInt64: CheckedContinuation<Void, Never>] = [:]
            var claimed: [Images.Key: UInt64] = [:]
            var room: CheckedContinuation<Void, Never>?
            let thread = Thread.Executor()
            let owners: Int

            nonisolated public let device: any MTLDevice

            public init?(keeping pixels: Cardinal? = nil, timing: Shader.Metal.Timing? = nil, among owners: Cardinal = 1) {
                guard let context = Context(keeping: pixels, timing: timing, among: owners) else { return nil }
                self.device = context.device
                self.context = context
                self.owners = Swift.max(Int(clamping: owners), 1)
            }
        }
    }

    extension Picture.Renderer.Metal.Owner {
        nonisolated public var unownedExecutor: UnownedSerialExecutor {
            unsafe thread.asUnownedSerialExecutor()
        }
    }

    extension Picture.Renderer.Metal.Owner {
        nonisolated public func make(_ picture: Picture.Making) async throws(Typesetting.Error) -> Picture {
            try await making.make(picture)
        }

        public func rendered(_ picture: Picture, over raster: Raster<Picture.Pixel>) async throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            let landed = try await flown(picture, in: Picture.Renderer.CPU.Canvas(raster).box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { _ = context.left() }
                return try context.rendered(picture, over: raster, done: done)
            }
            guard case .render(let drawn) = landed else { throw .unsupported }
            return drawn
        }

        public func encoded(_ picture: Picture, over raster: Raster<Picture.Pixel>) async throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> {
            let landed = try await flown(picture, in: Picture.Renderer.CPU.Canvas(raster).box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { _ = context.left() }
                return try context.encoded(picture, over: raster, done: done)
            }
            guard case .encode(let drawn) = landed else { throw .unsupported }
            return drawn
        }

        public func frame(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            as form: Picture.Drawing.Form
        ) async throws(Picture.Renderer.Error) -> Picture.Drawing.Frame {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: width), bottom: Int(clamping: height))
            var left: [Picture.Renderer.Metal.Fallback] = []
            let landed = try await flown(picture, in: box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { left = context.left() }
                return try context.framed(picture, width: width, height: height, over: background, encoded: form == .encoded, done: done)
            }
            switch landed {
            case .render(let drawn): return Picture.Drawing.Frame(pixels: .working(drawn), left: left)
            case .encode(let drawn): return Picture.Drawing.Frame(pixels: .encoded(drawn), left: left)
            case .stored, nil: throw .unsupported
            }
        }

        @concurrent
        static func made(
            _ picture: Picture,
            in box: Picture.Renderer.CPU.Box,
            kept: [Bool]
        ) async -> [Picture.Renderer.Metal.Outlines.Key: Picture.Renderer.Metal.Outlines.Outline] {
            Picture.Renderer.Metal.Outlines.Wanted(picture, in: box, kept: kept).made()
        }

        @concurrent
        static func parts(_ picture: Picture, in box: Picture.Renderer.CPU.Box) async -> Picture.Renderer.Metal.Outlines.Wanted {
            Picture.Renderer.Metal.Outlines.Wanted(parts: picture, in: box)
        }

        func take() -> UInt64 {
            let turn = turns.next
            turns.next += 1
            return turn
        }

        func pass(_ turn: UInt64) {
            claimed = claimed.filter { $0.value != turn }
            turns.serving = turn + 1
            waiting.removeValue(forKey: turns.serving)?.resume()
        }

        var bound: Int { Int(clamping: device.recommendedMaxWorkingSetSize / 4) / owners }

        func free() {
            room?.resume()
            room = nil
        }

        public func left() -> [Picture.Renderer.Metal.Fallback] {
            context.left()
        }

        public func draw(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            into texture: any MTLTexture
        ) async throws(Picture.Renderer.Error) {
            let width = Int(bitPattern: width)
            let height = Int(bitPattern: height)
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            _ = try await flown(picture, in: box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { _ = context.left() }
                return try context.presented(picture, width: width, height: height, over: background, into: texture, done: done)
            }
        }

        func flown(
            _ picture: Picture,
            in box: Picture.Renderer.CPU.Box,
            _ send: (inout Picture.Renderer.Metal.Context, @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void) throws(Picture.Renderer.Error) -> UInt64
        ) async throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Stores.Landed? {
            let parts = await Self.parts(picture, in: box)
            let turn = take()
            let kept = context.stores.kept(parts) { claimed[$0] != nil }
            for part in kept.parts { claimed[part] = turn }
            let made = await Self.made(picture, in: box, kept: kept.kept)
            if turns.serving != turn {
                await withCheckedContinuation { waiting[turn] = $0 }
            }
            while !context.stores.flights.isEmpty, context.stores.flying > bound {
                await withCheckedContinuation { room = $0 }
            }
            guard !Task.isCancelled else {
                pass(turn)
                throw .device(.init("commit()", reason: "the picture's task was cancelled"))
            }
            let (finished, sink) = AsyncStream<(number: UInt64, failure: Picture.Renderer.Error.Device?)>.makeStream()
            let first = context.stores.next
            let sent = dispatch(send, prepared: made) { number, failure in sink.yield((number, failure)) }
            pass(turn)
            var pending = Set((first..<context.stores.next).filter { context.stores.flights[$0] != nil })
            let own: UInt64? =
                switch sent {
                case .success(let number): number
                case .failure: nil
                }
            var landed: Picture.Renderer.Metal.Stores.Landed?
            var failed: Picture.Renderer.Error.Device?
            if !pending.isEmpty {
                await withTaskCancellationShield {
                    for await flight in finished {
                        let left = context.stores.land(flight.number, failure: flight.failure, reading: false)
                        free()
                        failed = failed ?? flight.failure
                        if flight.number == own { landed = left }
                        pending.remove(flight.number)
                        if pending.isEmpty { break }
                    }
                }
            }
            if let failed { throw .device(failed) }
            _ = try sent.get()
            guard case .stored(let box, let stored) = landed else { return landed }
            return .render(try await Self.raster(box, stored))
        }

        func dispatch(
            _ send: (inout Picture.Renderer.Metal.Context, @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void) throws(Picture.Renderer.Error) -> UInt64,
            prepared: [Picture.Renderer.Metal.Outlines.Key: Picture.Renderer.Metal.Outlines.Outline],
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) -> Result<UInt64, Picture.Renderer.Error> {
            context.stores.prepared = prepared
            defer { context.stores.prepared = [:] }
            do throws(Picture.Renderer.Error) {
                return .success(try send(&context, done))
            } catch {
                return .failure(error)
            }
        }

        @concurrent
        static func raster(_ box: Picture.Renderer.CPU.Box, _ stored: [SIMD4<Float16>]) async throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            try Picture.Renderer.CPU.Canvas(box: box, pixels: Picture.Renderer.Metal.Canvas.pixels(stored)).raster
        }
    }
#endif
