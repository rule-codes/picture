#if WebGPU
    import Picture
    import Picture_Sample
    import Testing

    @testable import Picture_CPU
    @testable import Picture_WebGPU

    @Suite
    struct `Picture.Renderer.WebGPU.Context Steps Tests` {
        typealias Context = Picture.Renderer.WebGPU.Context
        typealias Box = Picture.Renderer.CPU.Box
        typealias Whole = `Picture.Renderer.WebGPU.Context Tests`

        static let square = Box(left: 0, top: 0, right: 40, bottom: 40)
        static let nowhere = Picture.Transform(rows: [[0, 0, 0], [0, 0, 0]])

        static func rectangle(_ side: Double) -> Picture.Plane.Rectangle {
            Picture.Plane.Rectangle(llx: .quantized(0), lly: .quantized(0), urx: .quantized(side), ury: .quantized(side))
        }

        static func plan(_ picture: Picture) throws -> Picture.Renderer.Plan {
            try Picture.Renderer.Plan(picture, transform: .identity, studio: .dark, over: square)
        }

        static func state(_ transform: Picture.Transform = .identity) -> Picture.Renderer.WebGPU.State {
            .init(cpu: Picture.Renderer.CPU.State(transform: transform, mask: nil), mask: nil)
        }

        static func spot(_ area: Box) -> Picture.Renderer.WebGPU.Atlas.Spot {
            .init(page: nil, left: 0, top: 0, area: area, evenOdd: false, sides: SIMD4(0, 0, 40, 40))
        }

        static func draws(_ picture: Picture) throws -> [Swift.String] {
            var context = try Whole.context()
            try context.draw(picture, width: 40, height: 40, over: .transparent)
            return context.kernels
        }

        @Test
        func `Work of no size does nothing, and work beyond the limits of a dispatch is refused`() throws {
            var context = try Whole.context()
            let bound = Picture.Renderer.WebGPU.Bound()
            try context.dispatch("copy", 0, 5, bound)
            try context.dispatch("copy", 5, 0, bound)
            let none = context.kernels
            #expect(none.isEmpty)
            try context.dispatch("copy", Context.row, 65_535, bound)
            let some = context.kernels
            #expect(some == ["copy"])
            for (columns, rows) in [(Context.row + 1, 1), (1, 65_536)] {
                let failure = Whole.failure(&context) { context throws(Picture.Renderer.Error) in try context.dispatch("copy", columns, rows, bound) }
                #expect(failure == .unsupported)
            }
            let full = Box(left: 0, top: 0, right: Context.row, bottom: 1)
            _ = try context.encoded(.init(box: full, place: 0))
            try context.draw(.empty, width: 64, height: 65_535, over: .transparent)
            let threshold = Picture.Effect.threshold(.init(level: 0.3, knee: 0.2))
            let tone = try #require(try Picture.Renderer.CPU.Step.steps(threshold, .identity, .identity).first)
            _ = try context.applied(tone, threshold, to: .init(box: full, place: 0), over: full, under: .identity)
            let encoding = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                _ = try context.encoded(.init(box: Box(left: 0, top: 0, right: Context.row + 1, bottom: 1), place: 0))
            }
            #expect(encoding == .unsupported)
        }

        @Test
        func `A shader that does not exist is named in the failure`() throws {
            var pipelines = Picture.Renderer.WebGPU.Pipelines()
            #expect(throws: Picture.Renderer.Error.device(.init("Picture.Renderer.WebGPU.kernels[none]"))) { try pipelines.kernel("none") }
            #expect(throws: Picture.Renderer.Error.device(.init("Picture.Renderer.WebGPU.kernels[vertex_whole, fragment_none]"))) {
                try pipelines.stage(.init(vertex: "whole", fragment: "none"))
            }
            #expect(throws: Picture.Renderer.Error.device(.init("Picture.Renderer.WebGPU.kernels[vertex_none, fragment_brush]"))) {
                try pipelines.stage(.init(vertex: "none", fragment: "brush"))
            }
        }

        @Test
        func `Places of values are counted from where the values are, and nothing is written for none`() throws {
            var context = try Whole.context()
            let empty = context.empty
            let nothing = try context.take([UInt32]())
            #expect(nothing == empty)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(7)
            let places = try context.bases(bound)
            #expect(places == [7])
            bound.value(SIMD2<Int32>(1, 2))
            bound.value([UInt32]())
            bound.value(Int32(3))
            #expect(bound.words == [1, 2, 0, 3])
            let all = try context.bases(bound)
            #expect(all.count == 4)
            #expect(all[0] == 7)
            #expect(all[2] == all[1] + 2)
            #expect(all[3] == all[1] + 3)
        }

        @Test
        func `Words given back are taken again, once`() throws {
            var context = try Whole.context()
            let place = try context.take(words: 100)
            context.retire(place)
            context.retire(place)
            context.retire(.max)
            let shown = try context.blank(Self.square)
            context.retire(shown.place)
            let sheet = context.sheets[shown.place]
            #expect(sheet == nil)
            let first = try context.take(words: 100)
            let second = try context.take(words: 100)
            #expect(first == place)
            #expect(second != place)
        }

        @Test
        func `A shape the context does not know has no place on a page`() throws {
            var context = try Whole.context()
            let covered = Picture.Renderer.WebGPU.Covered(paint: .solid(.white), area: Self.square, coverage: .computed([]))
            for place in [0, 1] {
                let failure = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                    _ = try context.settled([(covered: covered, name: 99, place: place)], columns: 4, rows: 4)
                }
                #expect(failure == .unsupported)
            }
            let fresh = try Whole.context()
            #expect(throws: Picture.Renderer.Error.unsupported) { _ = try fresh.page(nil) }
        }

        @Test
        func `No jobs and no picture draw nothing`() throws {
            var context = try Whole.context()
            try context.run([], then: nil)
            let kernels = context.kernels
            let pages = context.pages.count
            #expect(kernels.isEmpty)
            #expect(pages == 0)
        }

        @Test
        func `A part drawn finer than it is shown is made smaller, and one drawn as fine is not`() throws {
            func image(_ samples: Cardinal) -> Picture {
                Picture([.image(Picture.Sample.content, in: Self.rectangle(40), scale: 1, samples: samples)])
            }
            #expect(try Self.draws(image(1)).contains("shrink") == false)
            #expect(try Self.draws(image(2)).contains("shrink"))
        }

        @Test
        func `An image of pixels, a part too large and a part never drawn are refused`() throws {
            let pixels = Picture.Image(try Raster<Picture.Pixel>(width: 4, height: 4, repeating: Picture.Color.white.pixel))
            let picture = Picture([.fill(Picture.Sample.triangle, .image(pixels))])
            var context = try Whole.context()
            let drawing = Whole.failure(&context) { context throws(Picture.Renderer.Error) in try context.draw(picture, width: 40, height: 40, over: .transparent) }
            #expect(drawing == .unsupported)
            let painting = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                let canvas = try context.blank(Self.square)
                try context.paint(pixels, Self.spot(Self.square), .identity, on: canvas, Self.state())
            }
            #expect(painting == .unsupported)
            let large = Picture.Image.Part(.empty, in: Self.rectangle(40_000), scale: 1)
            let listing = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                var jobs: [Context.Job] = []
                var listed: Set<Picture.Renderer.CPU.Cache.Key> = []
                try context.list(large, .init(large), under: .dark, &jobs, &listed)
            }
            #expect(listing == .unsupported)
            #expect(throws: Picture.Renderer.Error.unsupported) { _ = try Whole.context().sheet(of: large, .init(large), under: .dark) }
        }

        @Test
        func `Parts shown twice are kept, and let go once they hold half the heap`() throws {
            var context = try Whole.context(words: 65_536)
            var most = 0
            for number in 0..<30 {
                let content = Picture([Picture.Sample.fill(Picture.Sample.rectangle(0, 0, 20, Double(number + 1)), .white)])
                let picture = Picture([.image(content, in: Self.rectangle(40), scale: 1)])
                try context.draw(picture, width: 40, height: 40, over: .transparent)
                let before = context.kept.count
                try context.draw(picture, width: 40, height: 40, over: .transparent)
                let after = context.kept.count
                #expect(after == before + 1 || after == 1)
                #expect(context.lasting.count == after)
                most = Swift.max(most, after)
            }
            #expect(most > 1)
            #expect(most < 30)
        }

        @Test
        func `Paint and layers under a clip are drawn, and what is not a shape is refused`() throws {
            let clip = Picture.Clip(Picture.Sample.triangle)
            for layer in [Picture.Layer(Picture.Sample.content, opacity: 0.5), Picture.Layer(Picture.Sample.content, blend: .hue)] {
                let inside = Picture([.group(.init([.layer(layer)], clip: clip))])
                #expect(try Self.draws(inside).contains("composite") == (layer.blend == .hue))
            }
            let image = Picture([.group(.init([.image(Picture.Sample.content, in: Self.rectangle(40), scale: 1)], clip: clip))])
            #expect(throws: Never.self) { try Self.draws(image) }
            let sprites = Picture([.sprites(.init([.init(center: Picture.Sample.at(4, 4), radius: 3, color: .white)]))])
            #expect(throws: Picture.Renderer.Error.unsupported) { try Self.draws(sprites) }
        }

        @Test
        func `A shape or an effect under a transform without an inverse draws nothing or is refused`() throws {
            let shape = Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(.white)))
            #expect(try Context.covered(shape, Self.nowhere, Self.square).isEmpty)
            #expect(try Context.covered(shape, .identity, Self.square).count == 1)
            var context = try Whole.context()
            let canvas = try context.blank(Self.square)
            let covered = Picture.Renderer.WebGPU.Covered(paint: .solid(.white), area: Self.square, coverage: .computed([]))
            try context.draw(covered, Self.spot(Self.square), on: canvas, Self.state(Self.nowhere))
            let none = context.waiting[canvas.place]?.draws.count
            #expect(none == 0)
            for effect in [Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.25, size: 1.2)), .displacement(.init(seed: .init(1, 2), frequency: 0.2, amplitude: 2))] {
                let step = try #require(try Picture.Renderer.CPU.Step.steps(effect, .identity, .identity).first)
                let failure = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                    _ = try context.applied(step, effect, to: canvas, over: Self.square, under: Self.nowhere)
                }
                #expect(failure == .unsupported)
            }
        }

        @Test
        func `Steps are applied one by one, and a step or a size without a shader is refused`() throws {
            var context = try Whole.context()
            let canvas = try context.blank(Self.square)
            func step(_ effect: Picture.Effect) throws -> Picture.Renderer.CPU.Step {
                try #require(try Picture.Renderer.CPU.Step.steps(effect, .identity, .identity).first)
            }
            let grain = Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.25, size: 1.2))
            let grained = try context.applied(step(grain), grain, to: canvas, over: Self.square, under: .identity)
            #expect(grained.place != canvas.place)
            #expect(grained.box == Self.square)
            let blur = Picture.Effect.blur(.init(deviation: 1.5))
            let nothing = try context.applied(step(blur), blur, to: canvas, over: .empty, under: .identity)
            #expect(nothing.box == .empty)
            let wide = Picture.Effect.blur(.init(deviation: 20))
            let plain = try context.applied(step(wide), blur, to: canvas, over: Self.square, under: .identity)
            #expect(plain.box == Self.square)
            let zoom = Picture.Effect.zoom(.init(center: Picture.Sample.at(20, 20), amount: 0.2))
            let zooming = try step(zoom)
            let threshold = Picture.Effect.threshold(.init(level: 0.3, knee: 0.2))
            let toning = try step(threshold)
            let large = Box(left: 0, top: 0, right: Context.row + 1, bottom: 1)
            let refused = [
                Whole.failure(&context) { context throws(Picture.Renderer.Error) in _ = try context.applied(zooming, zoom, to: canvas, over: Self.square, under: .identity) },
                Whole.failure(&context) { context throws(Picture.Renderer.Error) in _ = try context.applied(toning, threshold, to: canvas, over: large, under: .identity) },
            ]
            #expect(refused == [.unsupported, .unsupported])
        }

        @Test
        func `Spreading over no size gives back the sheet, and a lattice without points is empty`() throws {
            var context = try Whole.context()
            let canvas = try context.blank(Self.square)
            let spread = try #require(Picture.Renderer.CPU.Spread(deviation: 1.5))
            let same = try context.spread(spread, canvas, over: .empty, down: false)
            #expect(same.place == canvas.place)
            let other = try context.spread(spread, canvas, over: Self.square, down: false)
            #expect(other.place != canvas.place)
            let lattice = Picture.Renderer.Lattice(.empty, back: (across: SIMD4(1, 0, 0, 0), down: SIMD4(0, 1, 0, 0)), frequency: 1, phase: 0)
            let table = try context.gradients(seed: [1, 2], lattice)
            let empty = context.empty
            #expect(table == empty)
        }

        @Test
        func `The coverage a picture should have is that of each fill, in the order drawn`() throws {
            let stroke = Picture.Shape.Stroke(.solid(.white), pen: .init(width: 2, join: .round, cap: .butt))
            let both = Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(.white)), stroke: stroke)
            let outside = Picture.Shape(Picture.Sample.rectangle(50, 50, 4, 4), fill: .init(.solid(.white)), stroke: .init(.solid(.white), pen: .init(width: 40, join: .round, cap: .butt)))
            let wanted = try Context.wanted(Self.plan([.shape(both), .shape(outside)]))
            #expect(wanted.covered.map(\.stroke) == [false, true, true])
            #expect(wanted.shares.count == 3)
            #expect(wanted.shares[0]?.count == wanted.covered[0].area.area)
            #expect(wanted.shares[0]?.contains(1) == true)
            #expect(wanted.shares[1] == nil)
            #expect(wanted.shares[2] == nil)
        }

        @Test
        func `The words of a finer sheet and of a field's tables are given back once they are read`() throws {
            var context = try Whole.context()
            let picture = Picture([.image(Picture.Sample.content, in: Self.rectangle(40), scale: 1, samples: 2)])
            try context.draw(picture, width: 40, height: 40, over: .transparent)
            let finer = context.spare[Context.size(80 * 80 * 2)]?.count
            #expect(finer == 1)
            var other = try Whole.context()
            let sheet = try other.blank(Self.square)
            let effect = Picture.Effect.displacement(.init(seed: .init(1, 2), frequency: 0.2, amplitude: 2))
            let step = try #require(try Picture.Renderer.CPU.Step.steps(effect, .identity, .identity).first)
            _ = try other.applied(step, effect, to: sheet, over: Self.square, under: .identity)
            let tables = other.spare.values.map(\.count).reduce(0, +)
            #expect(tables == 2)
        }

        @Test
        func `A layer whose sheet was never opened is left out`() throws {
            let layer = Picture.Layer(Picture.Sample.content, effects: [.blur(.init(deviation: 1.5))])
            var plan = try Self.plan([.layer(layer)])
            var unopened = plan
            unopened.commands.removeAll { if case .open = $0 { true } else { false } }
            var still = plan
            still.commands = plan.commands.map {
                guard case .step(var step) = $0 else { return $0 }
                step.transform = Self.nowhere
                return .step(step)
            }
            plan.commands.removeAll()
            for left in [unopened, still, plan] {
                var context = try Whole.context()
                let canvas = try context.blank(Self.square)
                try context.run([], then: (left, canvas))
                let kernels = context.kernels
                #expect(kernels.isEmpty)
                let sheets = context.sheets[canvas.place]
                #expect(sheets != nil)
            }
        }

        @Test
        func `A shape after grains drawn as one is still drawn`() throws {
            let grains = (0..<3).map { Picture.Effect.grain(.init(seed: .init(UInt64($0), 9), amount: 0.05, size: 1.3)) }
            let layer = Picture.Element.layer(Picture.Layer(Picture.Sample.content, effects: grains))
            let shape = Picture.Sample.fill(Picture.Sample.rectangle(4, 4, 20, 20), .white)
            func words(_ elements: [Picture.Element]) throws -> Int {
                var context = try Whole.context()
                try context.draw(Picture(elements), width: 40, height: 40, over: .transparent)
                return context.words
            }
            let alone = try words([layer])
            #expect(try words([layer, shape]) > alone)
        }

        @Test
        func `A stroke that is no union of pieces is covered by its outline, where it meets the canvas`() throws {
            func dot(_ x: Double) -> Picture.Shape {
                let point = Picture.Plane.Path(subpaths: [.init(start: Picture.Sample.at(x, 20), segments: [], isClosed: true)])
                return Picture.Shape(point, stroke: .init(.solid(.white), pen: .init(width: 6, join: .round, cap: .square)))
            }
            let line = Picture.Plane.Path(subpaths: [
                .init(start: Picture.Sample.at(4, 20), segments: [.line(.init(start: Picture.Sample.at(4, 20), end: Picture.Sample.at(30, 20)))], isClosed: false)
            ])
            let huge = Picture.Shape(line, stroke: .init(.solid(.white), pen: .init(width: 0, join: .round, cap: .square)))
            let point = Picture.Sample.at(4, 20)
            let back = Picture.Plane.Path(subpaths: [
                .init(
                    start: point,
                    segments: [.line(.init(start: point, end: Picture.Sample.at(30, 20))), .line(.init(start: Picture.Sample.at(30, 20), end: Picture.Sample.at(12, 20)))],
                    isClosed: false
                )
            ])
            let turning = Picture.Shape(back, stroke: .init(.solid(.white), pen: .init(width: 6, join: .round, cap: .butt)))
            guard case .computed? = try Context.covered(turning, .identity, Self.square).first?.coverage else {
                Issue.record("a line that turns straight back is drawn as pieces")
                return
            }
            for shape in [dot(20), dot(400), huge, turning] {
                var context = try Whole.context()
                try context.draw(Picture([.shape(shape)]), width: 40, height: 40, over: .transparent)
                for covered in try Context.covered(shape, .identity, Self.square) {
                    guard case .computed(let shares) = covered.coverage else { continue }
                    #expect(shares.count == covered.area.area)
                    #expect(covered.stroke)
                }
            }
            #expect(try Context.covered(dot(400), .identity, Self.square).isEmpty)
        }

        @Test
        func `A gradient over no length and one of no radius are their first color`() throws {
            let gradient = Picture.Gradient(evenly: [.white, Picture.Sample.red])
            let point = Picture.Sample.at(9, 9)
            for (paint, ramp) in [
                (Picture.Paint.linear(.init(from: point, to: point, gradient)), false), (.radial(.init(center: point, radius: 0, gradient)), false),
                (.linear(.init(from: point, to: Picture.Sample.at(9, 10), gradient)), true), (.radial(.init(center: point, radius: 1, gradient)), true),
            ] {
                var context = try Whole.context()
                let canvas = try context.blank(Self.square)
                context.pages[0] = context.spare(for: Self.square)
                let empty = context.empty
                try context.paint(paint, Self.spot(Self.square), .identity, on: canvas, Self.state())
                let bases = try #require(context.waiting[canvas.place]?.draws.first?.bases)
                #expect(bases.contains { $0 != empty })
                #expect(bases.filter { $0 == empty }.count == (ramp ? 2 : 5))
            }
        }

        @Test
        func `Paint beside the canvas is not drawn`() throws {
            var context = try Whole.context()
            let part = Picture.Image.Part(Picture.Sample.content, in: Self.rectangle(40), scale: 1)
            let image = Picture.Image(part, placement: part.placement)
            let sheet = try context.blank(Self.square)
            context.kept[.init(.init(part), under: .dark)] = sheet
            let canvas = try context.blank(Self.square)
            for paint in [Picture.Paint.solid(.white), .image(image)] {
                let before = context.waiting[canvas.place]?.draws.count ?? 0
                try context.paint(paint, Self.spot(Box(left: 50, top: 0, right: 60, bottom: 40)), .identity, on: canvas, Self.state())
                let beside = context.waiting[canvas.place]?.draws.count
                #expect(beside == before)
                if case .solid = paint { context.pages[0] = context.spare(for: Self.square) }
                try context.paint(paint, Self.spot(Box(left: 30, top: 0, right: 60, bottom: 40)), .identity, on: canvas, Self.state())
                let across = context.waiting[canvas.place]?.draws.last?.within
                #expect(across == SIMD4(30, 0, 10, 40))
            }
        }

        @Test
        func `A page last read long ago is taken for new shapes, and a picture of no size has no coverage`() throws {
            var context = try Whole.context()
            context.read = [0: -1]
            context.tenants = [:]
            try context.draw([Picture.Sample.fill(Picture.Sample.triangle, .white)], width: 40, height: 40, over: .transparent)
            #expect(context.read == [0: 1])
            #expect(context.tenants.keys.sorted() == [0])
            let nothing = Whole.failure(&context) { context throws(Picture.Renderer.Error) in try context.covering(Picture.Sample.content, width: 0, height: 4) { _ in } }
            #expect(nothing == .unsupported)
        }

        @Test
        func `A texture held back for a drawing that is given up is used again`() throws {
            var context = try Whole.context()
            let texture = context.spare(for: Self.square)
            var waiting = Picture.Renderer.WebGPU.Waiting()
            waiting.after = [texture]
            context.waiting[77] = waiting
            context.forget()
            let pooled = context.pool[SIMD2(40, 40)]?.count
            #expect(pooled == 1)
            #expect(context.waiting.isEmpty)
        }

        @Test(arguments: [0, 1, 2])
        func `A texture given up while others wait to read it is used again only after they are drawn`(readers: Int) throws {
            var context = try Whole.context()
            let box = Box(left: 0, top: 0, right: 8, bottom: 8)
            let size = SIMD2<Int32>(8, 8)
            let read = try context.blank(box)
            let texture = try context.target(of: read)
            for _ in 0..<readers {
                let canvas = try context.blank(Self.square)
                try context.draw(.init(vertex: "whole", fragment: "brush"), vertices: 3, .init(), textures: [texture], within: nil, on: canvas)
            }
            context.drop(read.place)
            let early = context.pool[size]?.count ?? 0
            #expect(early == (readers == 0 ? 1 : 0))
            var other = try Whole.context()
            swap(&context, &other)
            other.forget()
            let late = other.pool[size]?.count
            #expect(late == 1)
        }

        @Test
        func `A texture one drawing waits to read is used again once that is drawn or given up`() throws {
            let box = Box(left: 0, top: 0, right: 8, bottom: 8)
            for drawn in [true, false] {
                var context = try Whole.context()
                let read = try context.blank(box)
                let texture = try context.target(of: read)
                let canvas = try context.blank(Self.square)
                try context.draw(.init(vertex: "whole", fragment: "brush"), vertices: 3, .init(), textures: [texture], within: nil, on: canvas)
                context.drop(read.place)
                if drawn { context.emit(canvas.place) } else { context.drop(canvas.place) }
                let pooled = context.pool[SIMD2(8, 8)]?.count
                #expect(pooled == 1)
            }
        }

        @Test
        func `Words read back are a raster of the size asked for, or nothing`() {
            typealias Canvas = Picture.Renderer.WebGPU.Canvas
            let words = [UInt32](repeating: 0, count: 8)
            #expect(Canvas.raster(words, width: 2, height: 2)?.pixels.count == 4)
            #expect(Canvas.raster(words, width: 2, height: 3) == nil)
            #expect(Canvas.raster(nil, width: 2, height: 2) == nil)
            #expect(Canvas.carried(words)?.count == 4)
            #expect(Canvas.carried(nil) == nil)
            #expect(Canvas.encoded(words, width: 4, height: 2)?.pixels.count == 8)
            #expect(Canvas.encoded(words, width: 2, height: 2) == nil)
            #expect(Canvas.encoded(nil, width: 2, height: 2) == nil)
            let edges = Picture.Renderer.Edges(ends: [SIMD4(0, 0, 0, 4), SIMD4(4, 4, 2, 2), SIMD4(2, 2, 4, 0)], evenOdd: false)
            let covered = Picture.Renderer.WebGPU.Covered(paint: .solid(.white), area: Box(left: 0, top: 0, right: 4, bottom: 4), coverage: .edges(edges))
            let atlas = Picture.Renderer.WebGPU.Atlas([covered], columns: 4, rows: 4)
            let wanted = [[Float](repeating: 0.5, count: 16)]
            #expect(atlas.judged(nil, from: wanted) == nil)
            #expect(atlas.judged([0], from: wanted) == nil)
            #expect(atlas.judged([UInt32](repeating: 0, count: 32), from: wanted)?.worst == 0.5)
        }
    }
#endif
