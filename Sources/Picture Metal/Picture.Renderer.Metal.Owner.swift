#if Metal && canImport(Metal)
    import Thread
    public import Metal
    public import Shader
    public import Shader_Metal
    public import Picture
    public import Picture_Drawing
    import Picture_CPU

    extension Picture.Renderer.Metal {
        /// The one owner of a context: every picture drawn through it is encoded in one turn of its own, the wait
        /// for the GPU is outside it, and what the commands leave is taken in another turn. So pictures' commands
        /// are encoded one at a time while the GPU works on those sent before, and nothing interleaves inside a
        /// picture. Its turns run on a thread of its own, so that a picture is sent, and what the GPU finished is
        /// taken, however busy the shared threads are with building pictures and compressing frames.
        public actor Owner {
            var context: Context
            /// The owner of what making pictures keeps. It is not this one, whose turns all go to the GPU: pictures
            /// made in them left the GPU waiting.
            let making = Picture.Drawing.Owner()
            /// The turns handed out to pictures, and the one whose commands are encoded next: pictures are encoded
            /// in the order they asked, so what one is about to draw and keep, the next finds kept.
            var turns: (next: UInt64, serving: UInt64) = (0, 0)
            /// The pictures waiting for their turn.
            var waiting: [UInt64: CheckedContinuation<Void, Never>] = [:]
            /// The parts a picture not yet encoded will draw and keep, by its turn.
            var claimed: [Images.Key: UInt64] = [:]
            /// The picture whose turn it is, waiting for the GPU to finish some of what is in flight.
            var room: CheckedContinuation<Void, Never>?
            let thread = Thread.Executor()

            /// The GPU the owner draws on, for making the textures it draws into.
            nonisolated public let device: any MTLDevice

            /// An owner of a new context, `Context.init(keeping:timing:)`, or nil without a GPU.
            public init?(keeping pixels: Cardinal? = nil, timing: Shader.Metal.Timing? = nil) {
                guard let context = Context(keeping: pixels, timing: timing) else { return nil }
                self.device = context.device
                self.context = context
            }
        }
    }

    extension Picture.Renderer.Metal.Owner {
        nonisolated public var unownedExecutor: UnownedSerialExecutor {
            unsafe thread.asUnownedSerialExecutor()
        }
    }

    extension Picture.Renderer.Metal.Owner {
        /// A picture made with what the pictures made before it left.
        nonisolated public func make(_ picture: Picture.Making) async throws(Typesetting.Error) -> Picture {
            try await making.make(picture)
        }

        /// A picture drawn over a raster's pixels, as working pixels, once the GPU has finished.
        public func rendered(_ picture: Picture, over raster: Raster<Picture.Pixel>) async throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            let landed = try await flown(picture, in: Picture.Renderer.CPU.Canvas(raster).box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { _ = context.left() }
                return try context.rendered(picture, over: raster, done: done)
            }
            guard case .render(let drawn) = landed else { throw .unsupported }
            return drawn
        }

        /// A picture drawn over a raster's pixels, each pixel encoded by the GPU as `Pixel.BGRA(_:)`
        /// encodes it, once the GPU has finished.
        public func encoded(_ picture: Picture, over raster: Raster<Picture.Pixel>) async throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> {
            let landed = try await flown(picture, in: Picture.Renderer.CPU.Canvas(raster).box) { (context: inout Picture.Renderer.Metal.Context, done) throws(Picture.Renderer.Error) in
                defer { _ = context.left() }
                return try context.encoded(picture, over: raster, done: done)
            }
            guard case .encode(let drawn) = landed else { throw .unsupported }
            return drawn
        }

        /// A picture drawn over a background of `width` by `height` pixels, as the frame the drawing contract
        /// gives: its pixels in the form asked for, and the parts left to the renderer in pure Swift.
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

        /// The outlines a picture will ask for that depend on no canvas, but for those of the parts kept, worked
        /// out off the owner.
        @concurrent
        static func made(
            _ picture: Picture,
            in box: Picture.Renderer.CPU.Box,
            kept: [Bool]
        ) async -> [Picture.Renderer.Metal.Outlines.Key: Picture.Renderer.Metal.Outlines.Outline] {
            Picture.Renderer.Metal.Outlines.Wanted(picture, in: box, kept: kept).made()
        }

        /// The parts a picture paints with, listed off the owner.
        @concurrent
        static func parts(_ picture: Picture, in box: Picture.Renderer.CPU.Box) async -> Picture.Renderer.Metal.Outlines.Wanted {
            Picture.Renderer.Metal.Outlines.Wanted(parts: picture, in: box)
        }

        /// The next turn, for a picture that has now asked.
        func take() -> UInt64 {
            let turn = turns.next
            turns.next += 1
            return turn
        }

        /// Ends a turn once its picture's commands are sent or have failed: what it claimed is let go of, and the
        /// picture whose turn is next goes on.
        func pass(_ turn: UInt64) {
            claimed = claimed.filter { $0.value != turn }
            turns.serving = turn + 1
            waiting.removeValue(forKey: turns.serving)?.resume()
        }

        /// The bytes in flight above which no more commands are encoded: a quarter of what the GPU works well with,
        /// so a picture that takes much memory waits for those before it.
        var bound: Int { Int(clamping: device.recommendedMaxWorkingSetSize / 4) }

        /// Lets the picture waiting for room look again.
        func free() {
            room?.resume()
            room = nil
        }

        /// The parts left to the renderer in pure Swift since this was last asked, in the order they were met.
        public func left() -> [Picture.Renderer.Metal.Fallback] {
            context.left()
        }

        /// Draws a picture over a background of `width` by `height` pixels into the top left of a texture of 8-bit
        /// BGRA the GPU writes from its own memory, and returns once the GPU has finished: the texture holds the
        /// picture from then on.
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

        /// Draws a picture over a box. Off the owner, the parts it paints with are listed and the outlines its
        /// shapes will ask for worked out, but for those of parts kept here or claimed by a picture that asked
        /// before. Then it waits for its turn, and for room in flight, and sends its commands in one turn of the owner, waits outside it
        /// for every set sent to finish, landing each in a turn of its own as it does, and gives what the
        /// picture's own set left. Any set that failed on the GPU
        /// fails the picture with what the GPU said of it. A picture
        /// whose task is cancelled before its turn is not sent; one already sent is landed all the same.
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
            // swift-linter:disable:next state split across await
            // REASON: `made` holds outlines worked out from the picture alone, each under the key that decides it, so they stay right whatever the stores did during the awaits; the stores look up any outline missing from them as before.
            context.stores.prepared = made
            let (finished, sink) = AsyncStream<(number: UInt64, failure: Picture.Renderer.Error.Device?)>.makeStream()
            let first = context.stores.next
            let sent: Result<UInt64, Picture.Renderer.Error>
            do throws(Picture.Renderer.Error) {
                sent = .success(try send(&context) { number, failure in sink.yield((number, failure)) })
            } catch {
                sent = .failure(error)
            }
            context.stores.prepared = [:]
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
                // WHY: The GPU may read what the commands hold until it is done, so the wait goes on when cancelled.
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
            return .render(await Self.raster(box, stored))
        }

        /// The raster of a picture's pixels as the GPU holds them, made off the owner.
        @concurrent
        static func raster(_ box: Picture.Renderer.CPU.Box, _ stored: [SIMD4<Float16>]) async -> Raster<Picture.Pixel> {
            Picture.Renderer.CPU.Canvas(box: box, pixels: Picture.Renderer.Metal.Canvas.pixels(stored)).raster
        }
    }
#endif
