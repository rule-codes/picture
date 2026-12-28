#if WebGPU
    public import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        public struct Context: ~Copyable {
            var heap: Shader.WebGPU.Heap
            var pipelines = Pipelines()
            let levels: UInt32
            let empty: UInt32
            let base: Int
            var mark: Int
            var taken: [UInt32: Int] = [:]
            var spare: [Int: [UInt32]] = [:]
            var parts: [Picture.Renderer.CPU.Cache.Key: Canvas] = [:]
            var kept: [Picture.Renderer.CPU.Cache.Key: Canvas] = [:]
            var shown: Set<Picture.Renderer.CPU.Cache.Key> = []
            var pages: [Int: Shader.WebGPU.Texture] = [:]
            var known: [Picture.Renderer.WebGPU.Covered.Key: Int] = [:]
            var held: [Int: Picture.Renderer.WebGPU.Covered.Held] = [:]
            var next = 0
            var tenants: [Int: [Int]] = [:]
            var read: [Int: Int] = [:]
            var number = 0
            var sheets: [UInt32: Shader.WebGPU.Texture] = [:]
            var lasting: [UInt32: Shader.WebGPU.Texture] = [:]
            var fields: [Picture.Renderer.WebGPU.Field: (texture: Shader.WebGPU.Texture, seen: Int)] = [:]
            var waiting: [UInt32: Picture.Renderer.WebGPU.Waiting] = [:]
            var spent: [Shader.WebGPU.Texture] = []
            var pool: [SIMD2<Int32>: [Shader.WebGPU.Texture]] = [:]
            var peak = 0
            var last: (place: UInt32, stage: Shader.WebGPU.Stage)?
            #if DEBUG
                var work: [Picture.Renderer.WebGPU.Work]?
            #endif

            public init?(words: Cardinal = Cardinal(UInt(1) << 24)) {
                var heap = Shader.WebGPU.Heap(words: words)
                guard let levels = heap.take(Picture.Renderer.levels), let empty = heap.take([UInt32](repeating: 0, count: 16)) else { return nil }
                self.heap = heap
                self.levels = levels
                self.empty = empty
                self.base = Int(bitPattern: heap.top)
                self.mark = Int(bitPattern: heap.top)
            }
        }
    }

    @available(*, unavailable, message: "Its textures and pipelines are numbers in tables that only the JavaScript thread that made them holds.")
    extension Picture.Renderer.WebGPU.Context: Sendable {}

    extension Picture.Renderer.WebGPU.Context {
        public var words: Int { peak }

        public var kernels: [Swift.String] { pipelines.names }

        public mutating func present(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) {
            try draw(picture, width: width, height: height, over: background)
            show()
        }

        public mutating func draw(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) {
            last = nil
            let canvas = try drawn(picture, width: width, height: height, over: background)
            submit()
            last = (canvas.place, try pipelines.stage(.init(vertex: "whole", fragment: "presented", format: nil)))
        }

        @discardableResult
        public mutating func show() -> Bool {
            guard let last, let texture = sheets[last.place] else { return false }
            begin(nil, clear: .zero)
            draw(last.stage, vertices: 3, bases: [levels], textures: [texture], within: nil)
            end()
            submit()
            return true
        }

        public mutating func render(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            landed: @escaping @Sendable (Raster<Picture.Pixel>?) -> Void
        ) throws(Picture.Renderer.Error) {
            let canvas = try drawn(picture, width: width, height: height, over: background)
            let count = try Picture.Renderer.WebGPU.Canvas.words(in: canvas.box)
            try settle(canvas)
            submit()
            read(
                at: canvas.place,
                words: count,
                { landed(Picture.Renderer.WebGPU.Canvas.raster($0, width: width, height: height)) }
            )
        }

        public mutating func encode(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            landed: @escaping @Sendable (Raster<Pixel::Pixel.BGRA>?) -> Void
        ) throws(Picture.Renderer.Error) {
            let canvas = try drawn(picture, width: width, height: height, over: background)
            let area = canvas.box.area
            let target = try encoded(canvas)
            submit()
            read(
                at: target,
                words: area,
                { landed(Picture.Renderer.WebGPU.Canvas.encoded($0, width: width, height: height)) }
            )
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func encoded(_ canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> UInt32 {
            let area = canvas.box.area
            guard area <= Self.row else { throw .unsupported }
            let target = try take(words: area)
            if let texture = sheets[canvas.place], canvas.box.height <= 65_535 {
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.place(target)
                bound.place(levels)
                bound.value(SIMD2<Int32>(Int32(clamping: canvas.box.width), Int32(clamping: canvas.box.height)))
                try dispatch("encoding", canvas.box.width, canvas.box.height, bound, textures: [texture])
                return target
            }
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.place(target)
            bound.place(levels)
            bound.value(Int32(clamping: area))
            try dispatch("encode", area, 1, bound)
            return target
        }

        static var row: Int { 65_535 * 64 }

        mutating func drawn(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: width), bottom: Int(clamping: height))
            guard box.area > 0, box.area <= Self.row, box.height <= 65_535 else { throw .unsupported }
            let plan = try Picture.Renderer.Plan(picture, transform: .identity, studio: .dark, over: box)
            number &+= 1
            for (name, one) in held where number &- one.seen > 1 {
                known[one.key] = nil
                held[name] = nil
            }
            for (field, one) in fields where number &- one.seen > 1 {
                release(one.texture)
                fields[field] = nil
            }
            forget()
            try keep(plan)
            let canvas = try taken(over: box)
            sheets[canvas.place] = spare(for: box)
            waiting[canvas.place] = .init(clear: background.lanes)
            var jobs: [Job] = []
            var listed: Set<Picture.Renderer.CPU.Cache.Key> = []
            try list(before: plan, &jobs, &listed)
            try run(jobs, then: (plan, canvas))
            return canvas
        }

        mutating func take<Value>(_ values: [Value]) throws(Picture.Renderer.Error) -> UInt32 {
            guard !values.isEmpty else { return empty }
            guard let place = heap.take(values) else { throw .device(.init("Shader.WebGPU.Heap.take(_:)", reason: "the heap is full")) }
            note(.write(at: place, words: Picture.Renderer.WebGPU.Work.words(values)))
            peak = Swift.max(peak, Int(bitPattern: heap.top))
            return place
        }

        static func size(_ words: Int) -> Int {
            let words = Swift.max(words, 64)
            let low = (1 << (Int.bitWidth - (words - 1).leadingZeroBitCount - 4)) &- 1
            let (sum, overflow) = words.addingReportingOverflow(low)
            return overflow ? words : sum & ~low
        }

        mutating func take(words: Int) throws(Picture.Renderer.Error) -> UInt32 {
            let words = Self.size(words)
            if let place = spare[words]?.popLast() { return place }
            guard let place = heap.take(Cardinal(UInt(clamping: words))) else { throw .device(.init("Shader.WebGPU.Heap.take(_:)", reason: "the heap is full")) }
            taken[place] = words
            peak = Swift.max(peak, Int(bitPattern: heap.top))
            return place
        }

        mutating func retire(_ place: UInt32) {
            drop(place)
            guard let words = taken[place], spare[words]?.contains(place) != true else { return }
            spare[words, default: []].append(place)
        }

        mutating func dispatch(
            _ name: Swift.String,
            _ columns: Int,
            _ rows: Int,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?] = []
        ) throws(Picture.Renderer.Error) {
            guard columns > 0, rows > 0 else { return }
            guard rows <= 65_535, columns <= Self.row else { throw .unsupported }
            let kernel = try pipelines.kernel(name)
            dispatch(kernel, columns, rows, try bases(bound), textures)
        }

        mutating func bases(_ bound: Picture.Renderer.WebGPU.Bound) throws(Picture.Renderer.Error) -> [UInt32] {
            let values = bound.words.isEmpty ? empty : try take(bound.words)
            var bases: [UInt32] = []
            bases.reserveCapacity(bound.slots.count)
            for slot in bound.slots {
                switch slot {
                case .place(let place): bases.append(place)
                case .value(let offset): bases.append(try Self.place(offset, after: values))
                }
            }
            return bases
        }

        static func place(_ offset: Int, after place: UInt32) throws(Picture.Renderer.Error) -> UInt32 {
            guard let offset = UInt32(exactly: offset) else { throw .unsupported }
            let (sum, overflow) = place.addingReportingOverflow(offset)
            guard !overflow else { throw .unsupported }
            return sum
        }

        mutating func taken(over box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: Picture.Renderer.WebGPU.Canvas.words(in: box)))
        }

        mutating func canvas(_ box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = try taken(over: box)
            try copy(into: canvas, from: nil)
            return canvas
        }

        mutating func copied(_ box: Picture.Renderer.CPU.Box, from source: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = try taken(over: box)
            try copy(into: canvas, from: source)
            return canvas
        }

        mutating func copy(into target: Picture.Renderer.WebGPU.Canvas, from source: Picture.Renderer.WebGPU.Canvas?) throws(Picture.Renderer.Error) {
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(target.place)
            bound.value(target.box.corners)
            bound.place(source?.place ?? empty)
            bound.value(source?.box.corners ?? .zero)
            try dispatch("copy", target.box.width, target.box.height, bound)
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func covered(
            _ plan: Picture.Renderer.Plan
        ) throws(Picture.Renderer.Error) -> [(command: Int, covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)] {
            var all: [(command: Int, covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)] = []
            for (place, command) in plan.commands.enumerated() {
                guard case .shape(let shape, let sheet, let index) = command else { continue }
                let reach = plan.reach(index, in: try Picture.Renderer.WebGPU.element(sheet, of: plan.sheets).box)
                let (name, laid) = try laid(shape, Picture.Renderer.WebGPU.element(index, of: plan.states).transform, reach)
                for (number, covered) in laid.enumerated() { all.append((place, covered, name, number)) }
            }
            return all
        }

        mutating func unsettle() {
            for name in tenants.values.joined() { held[name]?.spots = nil }
            tenants = [:]
            read = [:]
        }

        mutating func settled(
            _ listed: [(covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)],
            columns: Int,
            rows: Int
        ) throws(Picture.Renderer.Error) -> [Picture.Renderer.WebGPU.Atlas.Spot?] {
            let wide = listed.reduce(Swift.max(columns, pages[0]?.columns ?? 1)) { Swift.max($0, $1.covered.area.width) }
            let tall = listed.reduce(Swift.max(rows, pages[0]?.rows ?? 1)) { Swift.max($0, $1.covered.area.height) }
            if let first = pages[0], first.columns != wide || first.rows != tall {
                unsettle()
                for page in pages.values { release(page) }
                pages = [:]
            }
            var fresh: [Picture.Renderer.WebGPU.Covered] = []
            var owners: [Int] = []
            var ordered: Set<Int> = []
            for one in listed where one.place == 0 {
                guard let shape = held[one.name] else { throw .unsupported }
                if let spots = shape.spots {
                    for spot in spots { if let page = spot?.page { read[page] = number } }
                } else if ordered.insert(one.name).inserted {
                    owners += shape.covered.map { _ in one.name }
                    fresh += shape.covered
                }
            }
            let atlas = Picture.Renderer.WebGPU.Atlas(fresh, columns: wide, rows: tall)
            var free = read.filter { $0.value != number }.keys.sorted()
            var numbers: [Int] = []
            for _ in atlas.pages {
                if let page = free.popLast() {
                    for name in tenants[page, default: []] { held[name]?.spots = nil }
                    tenants[page] = nil
                    read[page] = number
                    numbers.append(page)
                } else {
                    let page = read.count
                    read[page] = number
                    numbers.append(page)
                }
            }
            try cover(atlas, onto: numbers)
            var found: [Int: [Picture.Renderer.WebGPU.Atlas.Spot?]] = [:]
            for (name, spot) in zip(owners, atlas.spots) {
                let spot = try spot?.on(numbers)
                found[name, default: []].append(spot)
                if let page = spot?.page { tenants[page, default: []].append(name) }
            }
            for (name, spots) in found { held[name]?.spots = spots }
            var settled: [Picture.Renderer.WebGPU.Atlas.Spot?] = []
            settled.reserveCapacity(listed.count)
            for one in listed {
                guard let spots = held[one.name]?.spots else { throw .unsupported }
                settled.append(try Picture.Renderer.WebGPU.element(one.place, of: spots))
            }
            return settled
        }

        static func page(for atlas: Picture.Renderer.WebGPU.Atlas) -> Shader.WebGPU.Texture {
            Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float)
        }

        func page(_ number: Int?) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            guard let page = pages[number ?? 0] else { throw .unsupported }
            return page
        }

        mutating func cover(_ atlas: Picture.Renderer.WebGPU.Atlas, onto numbers: [Int]) throws(Picture.Renderer.Error) {
            let size = SIMD4<Float>(Float(atlas.columns), Float(atlas.rows), 0, 0)
            if pages.isEmpty { pages[0] = Self.page(for: atlas) }
            for (number, page) in zip(numbers, atlas.pages) {
                let texture: Shader.WebGPU.Texture
                if let known = pages[number], known.columns == atlas.columns, known.rows == atlas.rows {
                    texture = known
                } else {
                    if let known = pages[number] { release(known) }
                    texture = Self.page(for: atlas)
                    pages[number] = texture
                }
                begin(texture, clear: .zero)
                if !page.ends.isEmpty {
                    var bound = Picture.Renderer.WebGPU.Bound()
                    bound.place(try take(page.ends))
                    bound.place(try take(page.parts))
                    bound.value(size)
                    try draw(.init(vertex: "sweep", fragment: "swept", format: .rg16float, blend: .sum), vertices: 6, instances: page.ends.count, bound)
                }
                if !page.patches.isEmpty {
                    var bound = Picture.Renderer.WebGPU.Bound()
                    bound.place(try take(page.patches))
                    bound.place(try take(page.starts))
                    bound.value(size)
                    bound.place(try take(page.values))
                    try draw(.init(vertex: "patch", fragment: "patched", format: .rg16float, blend: .sum), vertices: 6, instances: page.patches.count, bound)
                }
                end()
            }
        }

        package mutating func covering(
            _ picture: Picture,
            width: Int,
            height: Int,
            landed: @escaping @Sendable ((worst: Float, held: Int)?) -> Void
        ) throws(Picture.Renderer.Error) {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            guard box.area > 0 else { throw .unsupported }
            let plan = try Picture.Renderer.Plan(picture, transform: .identity, studio: .dark, over: box)
            reset(to: mark)
            taken = [:]
            spare = [:]
            let (all, wanted) = try Self.wanted(plan)
            let atlas = Picture.Renderer.WebGPU.Atlas(all, columns: width, rows: height)
            unsettle()
            try cover(atlas, onto: Array(atlas.pages.indices))
            let page = Picture.Renderer.CPU.Box(left: 0, top: 0, right: atlas.columns, bottom: atlas.rows)
            let words = try Picture.Renderer.WebGPU.Canvas.words(in: page)
            let total = try Picture.Renderer.WebGPU.product(atlas.pages.count, words)
            let place = try take(words: total)
            for number in atlas.pages.indices {
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.place(try Self.place(Picture.Renderer.WebGPU.product(number, words), after: place))
                bound.value(page.corners)
                try dispatch("lower", page.width, page.height, bound, textures: [self.page(number)])
            }
            submit()
            read(
                at: place,
                words: total,
                { landed(atlas.judged($0, from: wanted)) }
            )
        }

        static func wanted(_ plan: Picture.Renderer.Plan) throws(Picture.Renderer.Error) -> (covered: [Picture.Renderer.WebGPU.Covered], shares: [[Float]?]) {
            var all: [Picture.Renderer.WebGPU.Covered] = []
            var expected: [[Float]?] = []
            for command in plan.commands {
                guard case .shape(let shape, let sheet, let index) = command else { continue }
                let transform = try Picture.Renderer.WebGPU.element(index, of: plan.states).transform
                let reach = plan.reach(index, in: try Picture.Renderer.WebGPU.element(sheet, of: plan.sheets).box)
                var rest = ArraySlice(try Self.covered(shape, transform, reach))
                all += rest
                if let fill = shape.fill {
                    let path = shape.path.transformed(by: transform)
                    let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach)
                    if area.area > 0, !rest.isEmpty {
                        expected.append(try Picture.Renderer.CPU.Canvas.coverage(of: path, rule: fill.rule, in: area))
                        rest.removeFirst()
                    }
                }
                expected += [[Float]?](repeating: nil, count: rest.count)
            }
            return (all, expected)
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func applied(
            _ step: Picture.Renderer.CPU.Step,
            _ effect: Picture.Effect,
            to sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            switch (step, effect) {
            case (.blur(let across, let down), _):
                guard box.area > 0 else { return try canvas(box) }
                if case .blur(let blur) = effect, let reduced = try self.reduced(blur, under: transform, sheet, over: box) { return reduced }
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
                let seeds = (across: [displacement.seed.first, displacement.seed.second], along: [displacement.seed.first, displacement.seed.second &+ 1])
                var values = Picture.Renderer.WebGPU.Bound()
                values.value(box.corners)
                values.value(rows(back).across)
                values.value(rows(back).down)
                values.value(rows(transform).across)
                values.value(rows(transform).down)
                values.value(SIMD4<Float>(Float(displacement.frequency), Float(displacement.amplitude), Float(displacement.phase), 0))
                values.value(seeds.across + seeds.along)
                let field = Picture.Renderer.WebGPU.Field(stage: "drift", frame: box, values: values.words)
                let drift: Shader.WebGPU.Texture
                if let found = fields[field] {
                    drift = found.texture
                } else {
                    let across = try gradients(seed: seeds.across, lattice)
                    let along = try gradients(seed: seeds.along, lattice)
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

        mutating func gradients(seed: [UInt64], _ lattice: Picture.Renderer.Lattice) throws(Picture.Renderer.Error) -> UInt32 {
            let count = lattice.count
            guard count > 0 else { return empty }
            let table = try take(words: Picture.Renderer.WebGPU.product(count, 4))
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(table)
            bound.value(seed)
            bound.value(lattice.origin)
            bound.value(lattice.size)
            try dispatch("gradients", count, 1, bound)
            return table
        }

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
            return result
        }

        static var grains: Int { 4 }

        mutating func grained(
            _ grains: [Picture.Effect.Grain],
            _ sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box,
            under transform: Picture.Transform
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            var result = sheet
            guard let back = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { throw .unsupported }
            var rest = grains[...]
            while !rest.isEmpty {
                let some = rest.prefix(Self.grains)
                rest = rest.dropFirst(Self.grains)
                var values = Picture.Renderer.WebGPU.Bound()
                values.value(box.corners)
                values.value(SIMD4<Float>(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0))
                values.value(SIMD4<Float>(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0))
                values.value(some.map { SIMD4<Float>(Float($0.size), Float($0.amount), 0, 0) })
                values.value(some.flatMap { [$0.seed.first, $0.seed.second] })
                values.value(Int32(clamping: some.count))
                let field = Picture.Renderer.WebGPU.Field(stage: "grit", frame: box, values: values.words)
                let changes: Shader.WebGPU.Texture =
                    if let found = fields[field] {
                        found.texture
                    } else {
                        try filled("grit", over: box, values)
                    }
                fields[field] = (changes, number)
                let texture = try texture(of: result)
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.value(box.corners)
                bound.value(result.box.corners)
                bound.value(Int32(clamping: some.count))
                let made = try staged("grained", over: box, bound, textures: [texture, changes])
                if result.place != sheet.place { retire(result.place) }
                result = made
            }
            return result
        }

        mutating func reduced(
            _ blur: Picture.Effect.Blur,
            under transform: Picture.Transform,
            _ sheet: Picture.Renderer.WebGPU.Canvas,
            over box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas? {
            guard let plan = try Picture.Renderer.Reduction(blur, under: transform, over: box) else { return nil }
            try settle(sheet)
            let grid = SIMD4<Int32>(Int32(clamping: plan.left), Int32(clamping: plan.top), Int32(clamping: plan.columns), Int32(clamping: plan.rows))
            let factor = SIMD2<Int32>(Int32(clamping: plan.factors.across), Int32(clamping: plan.factors.down))
            let smallBox = Picture.Renderer.CPU.Box(left: 0, top: 0, right: plan.columns, bottom: plan.rows)
            let small = try taken(over: smallBox)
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
            let result = try taken(over: box)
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
            bound.value(SIMD4<Int32>(Int32(clamping: columns), Int32(clamping: rows), down ? 1 : 0, Int32(clamping: offsets.count)))
            bound.place(try take(offsets))
            bound.place(try take(parameters))
            return try staged("spread", over: frame, bound, textures: [texture])
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func run(
            _ plan: Picture.Renderer.Plan,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ covered: [(command: Int, covered: Picture.Renderer.WebGPU.Covered)],
            _ spots: [Picture.Renderer.WebGPU.Atlas.Spot?],
            settled: Bool = true
        ) throws(Picture.Renderer.Error) {
            var canvases: [Int: Picture.Renderer.WebGPU.Canvas] = [:]
            canvases[0] = canvas
            var masks: [Int: (cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)] = [:]

            func mask(_ clipping: Picture.Renderer.Plan.Clipping) -> (cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)? {
                guard case .clip(let clip) = clipping else { return nil }
                return masks[clip]
            }
            func state(_ index: Int) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.State {
                let state = try Picture.Renderer.WebGPU.element(index, of: plan.states)
                return .init(cpu: Picture.Renderer.CPU.State(transform: state.transform, mask: nil, studio: state.studio), mask: mask(state.clip)?.gpu)
            }

            var laid = covered[...]
            var places = spots[...]
            var commands = ArraySlice(plan.commands)
            var passed = 0
            while let command = commands.popFirst() {
                let place = passed
                passed &+= 1
                switch command {
                case .shape(_, let sheet, let index):
                    while let one = laid.first, one.command == place {
                        laid = laid.dropFirst()
                        guard case let spot?? = places.popFirst(), let canvas = canvases[sheet] else { continue }
                        try draw(one.covered, spot, on: canvas, state(index))
                    }

                case .sprites, .scene, .pane, .layer:
                    throw .unsupported

                case .clip(let index):
                    let clip = try Picture.Renderer.WebGPU.element(index, of: plan.clips)
                    let made = try Picture.Renderer.CPU.Mask(clip, within: mask(clip.outer)?.cpu)
                    masks[index] = (made, Picture.Renderer.WebGPU.Mask(box: made.box, place: try take(made.values)))

                case .unclip(let index):
                    masks[index] = nil

                case .open(let index):
                    let sheet = try Picture.Renderer.WebGPU.element(index, of: plan.layers).content
                    canvases[sheet] = try blank(Picture.Renderer.WebGPU.element(sheet, of: plan.sheets).box)

                case .step(let step):
                    guard let sheet = canvases[step.from] else { continue }
                    let box = try Picture.Renderer.WebGPU.element(step.to, of: plan.sheets).box
                    var grains: [Picture.Effect.Grain] = []
                    var last = step
                    if case .grain(let grain) = step.effect {
                        grains.append(grain)
                        while case .step(let following)? = commands.first, following.layer == step.layer,
                            case .grain(let grain) = following.effect, try Picture.Renderer.WebGPU.element(following.to, of: plan.sheets).box == box
                        {
                            grains.append(grain)
                            last = following
                            commands = commands.dropFirst()
                            passed &+= 1
                        }
                    }
                    let made: Picture.Renderer.WebGPU.Canvas
                    if grains.isEmpty {
                        guard let inverse = Picture.Renderer.CPU.State(transform: step.transform, mask: nil).inverse else { continue }
                        let cpu = try Picture.Renderer.WebGPU.element(step.ordinal, of: Picture.Renderer.CPU.Step.steps(step.effect, step.transform, inverse))
                        made = try applied(cpu, step.effect, to: sheet, over: box, under: step.transform)
                    } else {
                        made = try grained(grains, sheet, over: box, under: step.transform)
                    }
                    if made.place != sheet.place { retire(sheet.place) }
                    canvases[step.from] = nil
                    canvases[last.to] = made

                case .composite(let index):
                    let layer = try Picture.Renderer.WebGPU.element(index, of: plan.layers)
                    guard let sheet = canvases[layer.result], let canvas = canvases[layer.onto] else { continue }
                    canvases[layer.result] = nil
                    let mask = mask(try Picture.Renderer.WebGPU.element(layer.state, of: plan.states).clip)?.gpu
                    let blends: (kind: Int32, [Shader.WebGPU.Blend])?
                    switch (Picture.Renderer.index(layer.layer.operator), Picture.Renderer.index(layer.layer.blend)) {
                    case (3, 0): blends = (0, [.over])
                    case (3, 1): blends = (0, [.init(source: .target, target: .sourceAlphaLeft), .init(source: .targetAlphaLeft, target: .one)])
                    case (6, 0): blends = (1, [.init(source: .zero, target: .sourceAlphaLeft)])
                    case (8, 0): blends = (2, [.init(source: .zero, target: .sourceAlphaLeft)])
                    default: blends = nil
                    }
                    if let blends, let within = Self.within(layer.visit, of: canvas) {
                        let texture = try texture(of: sheet)
                        var bound = Picture.Renderer.WebGPU.Bound()
                        bound.place(empty)
                        bound.value(canvas.box.corners)
                        bound.value(layer.visit.corners)
                        bound.place(empty)
                        bound.value(sheet.box.corners)
                        bound.place(mask?.place ?? empty)
                        bound.value(mask?.box.corners ?? .zero)
                        bound.value(SIMD4<Int32>(blends.kind, 0, mask == nil ? 0 : 1, 0))
                        bound.value(layer.layer.opacity)
                        for blend in blends.1 {
                            try draw(.init(vertex: "whole", fragment: "layered", blend: blend), vertices: 3, bound, textures: [texture], within: within, on: canvas)
                        }
                    } else if layer.visit.area > 0 {
                        try settle(sheet)
                        try settle(canvas)
                        var bound = Picture.Renderer.WebGPU.Bound()
                        bound.place(canvas.place)
                        bound.value(canvas.box.corners)
                        bound.value(layer.visit.corners)
                        bound.place(sheet.place)
                        bound.value(sheet.box.corners)
                        bound.place(mask?.place ?? empty)
                        bound.value(mask?.box.corners ?? .zero)
                        bound.value(SIMD4<Int32>(Picture.Renderer.index(layer.layer.operator), Picture.Renderer.index(layer.layer.blend), mask == nil ? 0 : 1, 0))
                        bound.value(layer.layer.opacity)
                        try dispatch("composite", layer.visit.width, layer.visit.height, bound)
                    }
                    retire(sheet.place)
                }
            }
            if settled { try settle(canvas) } else { emit(canvas.place) }
        }
    }

    extension Picture.Renderer.WebGPU.Context {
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
                covered = try Self.covered(shape, transform, reach)
                name = next
                next &+= 1
                known[key] = name
                held[name] = .init(key: key, covered: covered, spots: nil, seen: number)
            }
            for index in covered.indices {
                if let paint = covered[index].stroke ? shape.stroke?.paint : shape.fill?.paint { covered[index].paint = paint }
            }
            return (name, covered)
        }

        static func covered(
            _ shape: Picture.Shape,
            _ transform: Picture.Transform,
            _ reach: Picture.Renderer.CPU.Box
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
                    let edges = Picture.Renderer.Edges(rings, evenOdd: fill.rule == .evenodd, in: area)
                    covered.append(.init(paint: fill.paint, area: area, coverage: .edges(edges)))
                }
            }
            if let stroke = shape.stroke {
                let tolerance = Picture.Renderer.Edges.tolerance(transform)
                let outer = Picture.Renderer.CPU.Canvas.bounds(of: .shape(Picture.Shape(shape.path, stroke: stroke)), transform)
                if let outer, let rings = try Picture.Renderer.Edges.stroking(shape.path, with: stroke.pen, tolerance: tolerance) {
                    let area = outer.intersection(reach)
                    if area.area > 0 {
                        let edges = Picture.Renderer.Edges(rings, under: transform, evenOdd: false, in: area)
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

        mutating func draw(
            _ covered: Picture.Renderer.WebGPU.Covered,
            _ spot: Picture.Renderer.WebGPU.Atlas.Spot,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ state: Picture.Renderer.WebGPU.State
        ) throws(Picture.Renderer.Error) {
            guard let inverse = state.cpu.inverse else { return }
            try paint(covered.paint, spot, inverse, on: canvas, state)
        }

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
                    kind.x = 1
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
                    kind.x = 2
                    ramp = made
                    color = SIMD4(Float(map.xx / radius), Float(map.xy / radius), Float((map.x0 - radial.center[0]) / radius), 0)
                    gradient = SIMD4(Float(map.yx / radius), Float(map.yy / radius), Float((map.y0 - radial.center[1]) / radius), 0)
                } else {
                    color = made.pixel(at: Float(0.0)).lanes
                }

            case .image(let image):
                return try self.paint(image, spot, inverse, on: canvas, state)
            }
            kind.z = Int32(clamping: ramp?.pixels.count ?? 0)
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
            try draw(.init(vertex: "whole", fragment: "brush", blend: .over), vertices: 3, bound, textures: [page(spot.page)], within: within, on: canvas)
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func raise(_ canvas: Picture.Renderer.WebGPU.Canvas, into texture: Shader.WebGPU.Texture) throws(Picture.Renderer.Error) {
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            try dispatch("raise", canvas.box.width, canvas.box.height, bound, textures: [texture])
        }

        mutating func lowered(_ texture: Shader.WebGPU.Texture, over box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = try taken(over: box)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(box.corners)
            try dispatch("lower", box.width, box.height, bound, textures: [texture])
            return canvas
        }

        mutating func lower(_ texture: Shader.WebGPU.Texture, into canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) {
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            try dispatch("lower", canvas.box.width, canvas.box.height, bound, textures: [texture])
        }

        mutating func spare(for box: Picture.Renderer.CPU.Box) -> Shader.WebGPU.Texture {
            pool[SIMD2(Int32(clamping: box.width), Int32(clamping: box.height))]?.popLast()
                ?? Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
        }

        mutating func texture(of canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            emit(canvas.place)
            return try target(of: canvas)
        }

        mutating func target(of canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            if let texture = sheets[canvas.place] ?? lasting[canvas.place] { return texture }
            let texture = spare(for: canvas.box)
            try raise(canvas, into: texture)
            sheets[canvas.place] = texture
            return texture
        }

        mutating func blank(_ box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = try taken(over: box)
            sheets[canvas.place] = spare(for: box)
            waiting[canvas.place] = .init(clear: .zero)
            return canvas
        }

        mutating func staged(
            _ fragment: Swift.String,
            over box: Picture.Renderer.CPU.Box,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?]
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = try taken(over: box)
            let texture = spare(for: box)
            sheets[canvas.place] = texture
            begin(texture, clear: .zero)
            try draw(.init(vertex: "whole", fragment: fragment), vertices: 3, bound, textures: textures)
            end()
            return canvas
        }

        mutating func filled(
            _ fragment: Swift.String,
            over box: Picture.Renderer.CPU.Box,
            _ bound: Picture.Renderer.WebGPU.Bound
        ) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            let texture = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
            begin(texture, clear: .zero)
            try draw(.init(vertex: "whole", fragment: fragment), vertices: 3, bound)
            end()
            return texture
        }

        mutating func emit(_ place: UInt32) {
            guard let one = waiting.removeValue(forKey: place) else { return }
            if let texture = sheets[place] {
                begin(texture, clear: one.clear)
                for draw in one.draws {
                    self.draw(draw.stage, vertices: draw.vertices, bases: draw.bases, textures: draw.textures, within: draw.within)
                }
                end()
            }
            for texture in one.after { pooled(texture) }
        }

        mutating func forget() {
            for place in Array(sheets.keys) { drop(place) }
            for one in waiting.values { for texture in one.after { pooled(texture) } }
            waiting = [:]
            for texture in spent { pooled(texture) }
            spent = []
        }

        mutating func pooled(_ texture: Shader.WebGPU.Texture) {
            pool[SIMD2(Int32(clamping: texture.columns), Int32(clamping: texture.rows)), default: []].append(texture)
        }

        mutating func settle(_ canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) {
            emit(canvas.place)
            guard let texture = sheets[canvas.place] else { return }
            try lower(texture, into: canvas)
            drop(canvas.place)
        }

        mutating func drop(_ place: UInt32) {
            if let gone = waiting.removeValue(forKey: place) { for texture in gone.after { pooled(texture) } }
            guard let texture = sheets.removeValue(forKey: place) else { return }
            let readers = waiting.filter { $0.value.reads.contains(texture) }.map(\.key)
            switch readers.count {
            case 0: pooled(texture)
            case 1: waiting[readers[0]]?.after.append(texture)
            default: spent.append(texture)
            }
        }

        static func within(_ area: Picture.Renderer.CPU.Box, of canvas: Picture.Renderer.WebGPU.Canvas) -> SIMD4<Int32>? {
            let met = area.intersection(canvas.box)
            guard met.area > 0 else { return nil }
            return SIMD4(
                Int32(clamping: met.left - canvas.box.left),
                Int32(clamping: met.top - canvas.box.top),
                Int32(clamping: met.width),
                Int32(clamping: met.height)
            )
        }

        mutating func draw(
            _ drawing: Picture.Renderer.WebGPU.Pipelines.Drawing,
            vertices: Int,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?] = [],
            within area: SIMD4<Int32>? = nil,
            on canvas: Picture.Renderer.WebGPU.Canvas
        ) throws(Picture.Renderer.Error) {
            let stage = try pipelines.stage(drawing)
            let bases = try bases(bound)
            if waiting[canvas.place] == nil { _ = try target(of: canvas) }
            waiting[canvas.place, default: .init()].draws.append(.init(stage: stage, vertices: vertices, bases: bases, textures: textures, within: area))
            for case let texture? in textures { waiting[canvas.place]?.reads.insert(texture) }
        }

        mutating func draw(
            _ drawing: Picture.Renderer.WebGPU.Pipelines.Drawing,
            vertices: Int,
            instances: Int = 1,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?] = [],
            within area: SIMD4<Int32>? = nil
        ) throws(Picture.Renderer.Error) {
            let stage = try pipelines.stage(drawing)
            draw(stage, vertices: vertices, instances: instances, bases: try bases(bound), textures: textures, within: area)
        }

        package mutating func carried(
            _ pixels: [Picture.Pixel],
            width: Int,
            height: Int,
            by offset: SIMD2<Float>,
            landed: @escaping @Sendable ([Picture.Pixel]?) -> Void
        ) throws(Picture.Renderer.Error) {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            guard box.area > 0, pixels.count == box.area else { throw .unsupported }
            reset(to: mark)
            taken = [:]
            spare = [:]
            let count = try Picture.Renderer.WebGPU.Canvas.words(in: box)
            let words = pixels.flatMap { pixel -> [UInt32] in
                let lanes = SIMD4<Float16>(pixel.lanes)
                return [UInt32(lanes.x.bitPattern) | UInt32(lanes.y.bitPattern) << 16, UInt32(lanes.z.bitPattern) | UInt32(lanes.w.bitPattern) << 16]
            }
            let source = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words))
            let first = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
            let second = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
            try raise(source, into: first)
            begin(second, clear: .zero)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.value(SIMD4<Float>(offset.x, offset.y, 0, 0))
            try draw(.init(vertex: "whole", fragment: "shown"), vertices: 3, bound, textures: [first])
            end()
            let canvas = try lowered(second, over: box)
            release(first)
            release(second)
            submit()
            read(
                at: canvas.place,
                words: count,
                { landed(Picture.Renderer.WebGPU.Canvas.carried($0)) }
            )
        }
    }
#endif
