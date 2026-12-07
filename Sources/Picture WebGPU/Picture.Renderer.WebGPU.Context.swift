#if WebGPU
    public import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        /// What pictures are drawn into on the browser's GPU: the kernels and the heap every buffer lies in. A
        /// picture is drawn by commands sent to the GPU without waiting for them, since a page cannot wait for the
        /// GPU within a turn; its pixels are read back, where they are wanted, on a later turn.
        ///
        /// It draws shapes, filled and stroked with a solid colour, a gradient or a part of a picture, groups with
        /// their transforms and clips, and layers with blurs, grains, thresholds and displacements. A picture holding anything
        /// else, which only the renderer in pure Swift draws yet, fails with `.unsupported`: no part is drawn on the
        /// CPU between the GPU's commands, as the Metal renderer does, since that needs the GPU's pixels within the
        /// turn.
        public struct Context: ~Copyable {
            var heap: Shader.WebGPU.Heap
            var pipelines = Pipelines()
            /// The places of what stays from picture to picture: the levels encoding reads, and a few zero words for
            /// a buffer a kernel binds and does not read.
            let levels: UInt32
            let empty: UInt32
            /// The first word after what always stays, and the first word after what stays for now: the kept parts.
            let base: Int
            var mark: Int
            /// The words of each place only the GPU writes, taken for the picture being drawn.
            var taken: [UInt32: Int] = [:]
            /// The places only the GPU writes that the commands so far have finished with, by their words: a later
            /// command of the same picture, which the GPU runs after every earlier one, takes one again.
            var spare: [Int: [UInt32]] = [:]
            /// The sheets of the parts of pictures drawn for the picture being drawn.
            var parts: [(key: Picture.Renderer.CPU.Cache.Key, sheet: Canvas)] = []
            /// The sheets of parts kept from picture to picture, below `mark`: a part two pictures in a row show,
            /// as a mark's paper is shown on every frame, is drawn once more and then read from its sheet.
            var kept: [Picture.Renderer.CPU.Cache.Key: Canvas] = [:]
            /// The parts the picture drawn before showed.
            var shown: Set<Picture.Renderer.CPU.Cache.Key> = []
            /// The textures that hold the coverage of the picture being drawn, a page of its atlas each, kept from
            /// picture to picture.
            var pages: [Shader.WebGPU.Texture] = []
            /// What the shapes of the pictures drawn last cover, by what their coverage follows from: a shape that a
            /// picture shows again, as most of a mark's are shown on every frame, has neither its edges worked
            /// out again nor its coverage drawn again.
            /// A key is looked up once for a shape, and gives the number its coverage is held under.
            var known: [Picture.Renderer.WebGPU.Covered.Key: Int] = [:]
            var held: [Int: Picture.Renderer.WebGPU.Covered.Held] = [:]
            var next = 0
            /// The numbers of the held coverages each page of the atlas holds, and the number of the picture that
            /// read the page last.
            var tenants: [[Int]] = []
            var read: [Int] = []
            /// The number of the picture being drawn.
            var number = 0
            /// The texture that holds a canvas's pixels while the heap does not, by the canvas's place.
            var sheets: [UInt32: Shader.WebGPU.Texture] = [:]
            /// The textures of the kept parts' sheets, by the sheet's place: they hold what the heap holds there,
            /// from picture to picture.
            var lasting: [UInt32: Shader.WebGPU.Texture] = [:]
            /// The textures of fields of noise, with the number of the picture that read each last: a grain's or a
            /// displacement's noise over a layer is worked out once and read again by every picture that shows
            /// the layer unchanged.
            var fields: [Picture.Renderer.WebGPU.Field: (texture: Shader.WebGPU.Texture, seen: Int)] = [:]
            /// The draws that wait for a canvas's one pass, by the canvas's place: a sheet is drawn in one pass,
            /// made when its pixels are first read, so that a layer drawn between two of its shapes does not end
            /// its pass and begin it again.
            var waiting: [UInt32: Picture.Renderer.WebGPU.Waiting] = [:]
            /// The textures that more than one waiting pass reads: given back when the next picture begins.
            var spent: [Shader.WebGPU.Texture] = []
            /// The textures of sheets that no canvas is painted on now, by their columns and rows.
            var pool: [SIMD2<Int32>: [Shader.WebGPU.Texture]] = [:]
            /// The most words of the heap any picture has reached so far.
            var peak = 0
            /// The place of the canvas of the picture drawn last for the page's canvas: its texture holds the
            /// picture until the next is drawn.
            var last: UInt32?

            /// A context with a heap of so many words on the page's device; nil where the heap does not hold what
            /// stays.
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

    extension Picture.Renderer.WebGPU.Context {
        /// The most words of the heap any picture drawn so far has reached, kept sheets included: what a heap must
        /// hold for these pictures.
        public var words: Int { peak }

        /// The names of the kernels handed to the page to compile so far: those the pictures drawn have used.
        public var kernels: [Swift.String] { pipelines.names }

        /// Draws a picture over a background of `width` by `height` pixels into the page's canvas, each pixel encoded
        /// as `Pixel.BGRA(_:)` encodes it, and sends the commands without waiting for them: `draw` and `show` at
        /// once.
        ///
        /// The page's canvas gives a texture for one frame only, so this is for a picture the GPU draws well within
        /// a frame. A page that cannot know this draws with `draw(_:width:height:over:)`, waits for the GPU, and
        /// puts the drawn picture into the canvas with `show()` in the frame it is shown in.
        public mutating func present(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) {
            try draw(picture, width: width, height: height, over: background)
            show()
        }

        /// Draws a picture over a background of `width` by `height` pixels into a texture, where `show()` finds
        /// it, and sends the commands without waiting for them.
        public mutating func draw(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) {
            last = nil
            let canvas = try drawn(picture, width: width, height: height, over: background)
            emit(canvas.place)
            Shader.WebGPU.submit()
            last = canvas.place
        }

        /// Puts the picture `draw(_:width:height:over:)` drew last into the page's canvas, for the frame the page
        /// is in: each pixel encoded as `Pixel.BGRA(_:)` encodes it, the colours multiplied by their alpha, in
        /// one pass from the picture's texture. False where no picture is drawn.
        @discardableResult
        public mutating func show() -> Bool {
            guard let last, let texture = sheets[last] else { return false }
            let stage: Shader.WebGPU.Stage
            do throws(Picture.Renderer.Error) {
                stage = try pipelines.stage(.init(vertex: "whole", fragment: "presented", format: nil))
            } catch {
                return false
            }
            Shader.WebGPU.Pass.begin(nil, clear: .zero)
            stage.draw(vertices: 3, instances: 1, bases: [levels], textures: [texture], within: nil)
            Shader.WebGPU.Pass.end()
            Shader.WebGPU.submit()
            return true
        }

        /// Draws a picture over a background of `width` by `height` pixels, sends the commands, and reads the working
        /// pixels back: `landed` is called on a later turn of the page with the raster, or nil where it could not
        /// be read.
        public mutating func render(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            landed: @escaping @Sendable (Raster<Picture.Pixel>?) -> Void
        ) throws(Picture.Renderer.Error) {
            let canvas = try drawn(picture, width: width, height: height, over: background)
            try settle(canvas)
            Shader.WebGPU.submit()
            Shader.WebGPU.read(
                at: canvas.place,
                words: Cardinal(UInt(clamping: canvas.box.area * Picture.Renderer.WebGPU.Canvas.words)),
                { words in
                    guard let words else { return landed(nil) }
                    do throws(Raster<Picture.Pixel>.Error) {
                        landed(try Raster(width: width, height: height, pixels: Picture.Renderer.WebGPU.Canvas.pixels(words)))
                    } catch {
                        landed(nil)
                    }
                }
            )
        }

        /// Draws a picture over a background of `width` by `height` pixels, encodes each pixel on the GPU as
        /// `Pixel.BGRA(_:)` does, sends the commands, and reads the encoded pixels back: `landed` is called on a
        /// later turn of the page with the raster, or nil where it could not be read.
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
            Shader.WebGPU.submit()
            Shader.WebGPU.read(
                at: target,
                words: Cardinal(UInt(clamping: area)),
                { words in
                    guard let words else { return landed(nil) }
                    let pixels = words.compactMap { word in
                        Pixel::Pixel.BGRA(
                            blue: UInt8(truncatingIfNeeded: word),
                            green: UInt8(truncatingIfNeeded: word >> 8),
                            red: UInt8(truncatingIfNeeded: word >> 16),
                            alpha: UInt8(truncatingIfNeeded: word >> 24)
                        )
                    }
                    guard pixels.count == words.count else { return landed(nil) }
                    do throws(Raster<Pixel::Pixel.BGRA>.Error) {
                        landed(try Raster(width: width, height: height, pixels: pixels))
                    } catch {
                        landed(nil)
                    }
                }
            )
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        /// The place of a canvas's pixels encoded on the GPU as `Pixel.BGRA(_:)` encodes each, a word a pixel.
        mutating func encoded(_ canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> UInt32 {
            let area = canvas.box.area
            guard area <= Self.row else { throw .unsupported }
            let target = try take(words: area)
            emit(canvas.place)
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

        /// The most places a kernel run over a canvas as one long row may visit: WebGPU allows 65,535 groups of 64
        /// along an axis.
        static var row: Int { 65_535 * 64 }

        /// The canvas of a picture drawn over a background of `width` by `height` pixels, by the commands made
        /// here and not yet sent. What the picture drawn before took of the heap is given back first.
        mutating func drawn(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: width), bottom: Int(clamping: height))
            guard box.area > 0, box.area <= Self.row, box.height <= 65_535 else { throw .unsupported }
            let plan = try Picture.Renderer.Plan(picture, transform: .identity, studio: .dark, over: box)
            number += 1
            for (name, one) in held where one.seen + 1 < number {
                known[one.key] = nil
                held[name] = nil
            }
            for (field, one) in fields where one.seen + 1 < number {
                one.texture.release()
                fields[field] = nil
            }
            // WHY: The picture drawn before left its canvas in a texture, and a drawing that failed may have left
            // more. They hold nothing of this picture, and a part kept for it may take one's place on the heap.
            forget()
            try keep(plan)
            forget()
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            // WHY: The canvas begins as a texture cleared to the background, so no pixel of it is flooded on the
            // heap and then put into a texture.
            sheets[canvas.place] = spare(for: box)
            waiting[canvas.place] = .init(clear: background.lanes)
            var jobs: [Job] = []
            var listed: Set<Picture.Renderer.CPU.Cache.Key> = []
            try list(before: plan, &jobs, &listed)
            try run(jobs, then: (plan, canvas))
            return canvas
        }

        /// A place on the heap holding a copy of values, written before the commands sent next run.
        mutating func take<Value>(_ values: [Value]) throws(Picture.Renderer.Error) -> UInt32 {
            guard !values.isEmpty else { return empty }
            guard let place = heap.take(values) else { throw .device(.init("Shader.WebGPU.Heap.take(_:)", reason: "the heap is full")) }
            peak = Swift.max(peak, Int(bitPattern: heap.top))
            return place
        }

        /// The words a place of at least so many words takes: the next of eight sizes to each doubling, so that a
        /// place given up fits a later one of nearly its size, at a cost of an eighth at most.
        static func size(_ words: Int) -> Int {
            let words = Swift.max(words, 1)
            guard words > 64 else { return 64 }
            let step = 1 << Swift.max(Int.bitWidth - (words - 1).leadingZeroBitCount - 4, 0)
            return (words + step - 1) / step * step
        }

        /// A place on the heap of so many words, which the commands sent next write before they read: one a
        /// command before them has finished with, where there is one of that size.
        mutating func take(words: Int) throws(Picture.Renderer.Error) -> UInt32 {
            let words = Self.size(words)
            if let place = spare[words]?.popLast() { return place }
            guard let place = heap.take(Cardinal(UInt(clamping: words))) else { throw .device(.init("Shader.WebGPU.Heap.take(_:)", reason: "the heap is full")) }
            taken[place] = words
            peak = Swift.max(peak, Int(bitPattern: heap.top))
            return place
        }

        /// Gives up a place only the GPU writes, whose last use is among the commands made so far.
        mutating func retire(_ place: UInt32) {
            drop(place)
            guard let words = taken[place], spare[words]?.contains(place) != true else { return }
            spare[words, default: []].append(place)
        }

        /// Runs a kernel at every place of a grid, after every command before it, with what it binds; nothing for
        /// an empty grid.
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
            kernel.dispatch(columns: Cardinal(UInt(clamping: columns)), rows: Cardinal(UInt(clamping: rows)), bases: try bases(bound), textures: textures)
        }

        /// The place on the heap of each argument a command binds, its small values written to the heap in one
        /// block.
        mutating func bases(_ bound: Picture.Renderer.WebGPU.Bound) throws(Picture.Renderer.Error) -> [UInt32] {
            let values = bound.words.isEmpty ? empty : try take(bound.words)
            return bound.slots.map { slot in
                switch slot {
                case .place(let place): place
                case .value(let offset): values + UInt32(offset)
                }
            }
        }

        /// A transparent canvas over a box.
        mutating func canvas(_ box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            try copy(into: canvas, from: nil)
            return canvas
        }

        /// A canvas over a box holding another's pixels where the boxes overlap and transparent pixels elsewhere.
        mutating func copied(_ box: Picture.Renderer.CPU.Box, from source: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            try copy(into: canvas, from: source)
            return canvas
        }

        /// Fills a canvas with another's pixels where the boxes overlap, and with transparent pixels elsewhere,
        /// or everywhere without another.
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
        /// What every shape of a plan puts down, in the order of the plan's commands, with the command of each, the
        /// number it is held under, and its place among what is held there.
        mutating func covered(
            _ plan: Picture.Renderer.Plan
        ) throws(Picture.Renderer.Error) -> [(command: Int, covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)] {
            var all: [(command: Int, covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)] = []
            for (place, command) in plan.commands.enumerated() {
                guard case .shape(let shape, let sheet, let index) = command else { continue }
                let reach = plan.reach(index, in: plan.sheets[sheet].box)
                let (name, laid) = try laid(shape, plan.states[index].transform, reach)
                for (number, covered) in laid.enumerated() { all.append((place, covered, name, number)) }
            }
            return all
        }

        /// Lets go of where every held coverage lies in the atlas: every page is free to be drawn anew.
        mutating func unsettle() {
            for name in tenants.joined() { held[name]?.spots = nil }
            tenants = []
            read = []
        }

        /// Where each of the listed coverages lies in the atlas. One whose page still holds it from an earlier
        /// picture stays there; the others are laid on pages that the pictures before this one read last, or on
        /// new ones, and those pages are drawn. So a mark whose shapes stay from frame to frame has only its
        /// moving shapes drawn into the atlas.
        mutating func settled(
            _ listed: [(covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)],
            columns: Int,
            rows: Int
        ) throws(Picture.Renderer.Error) -> [Picture.Renderer.WebGPU.Atlas.Spot?] {
            let wide = listed.reduce(Swift.max(columns, pages.first?.columns ?? 1)) { Swift.max($0, $1.covered.area.width) }
            let tall = listed.reduce(Swift.max(rows, pages.first?.rows ?? 1)) { Swift.max($0, $1.covered.area.height) }
            if let first = pages.first, first.columns != wide || first.rows != tall {
                unsettle()
                for page in pages { page.release() }
                pages = []
            }
            var fresh: [Picture.Renderer.WebGPU.Covered] = []
            var starts: [Int: Int] = [:]
            for one in listed where one.place == 0 {
                if let spots = held[one.name]?.spots {
                    for spot in spots { if let page = spot?.page { read[page] = number } }
                } else if starts[one.name] == nil {
                    starts[one.name] = fresh.count
                    fresh += held[one.name]?.covered ?? []
                }
            }
            let atlas = Picture.Renderer.WebGPU.Atlas(fresh, columns: wide, rows: tall)
            var free = read.indices.filter { read[$0] != number }
            var numbers: [Int] = []
            for _ in atlas.pages {
                if let page = free.popLast() {
                    for name in tenants[page] { held[name]?.spots = nil }
                    tenants[page] = []
                    read[page] = number
                    numbers.append(page)
                } else {
                    tenants.append([])
                    read.append(number)
                    numbers.append(read.endIndex - 1)
                }
            }
            try cover(atlas, onto: numbers)
            for (name, start) in starts {
                let count = held[name]?.covered.count ?? 0
                let spots = atlas.spots[start..<start + count].map { $0?.on(numbers) }
                held[name]?.spots = spots
                for spot in spots { if let page = spot?.page { tenants[page].append(name) } }
            }
            return listed.map { one in held[one.name]?.spots.flatMap { $0.indices.contains(one.place) ? $0[one.place] : nil } }
        }

        /// Fills the pages of an atlas on the GPU, each into the texture of a number, a pass to a page: every edge
        /// of the page's shapes as one rectangle, their shares added up in each pixel.
        mutating func cover(_ atlas: Picture.Renderer.WebGPU.Atlas, onto numbers: [Int]) throws(Picture.Renderer.Error) {
            let size = SIMD4<Float>(Float(atlas.columns), Float(atlas.rows), 0, 0)
            // WHY: A paint binds a page even where its shape is a rectangle, which reads none.
            if pages.isEmpty { pages.append(Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float)) }
            for (number, page) in zip(numbers, atlas.pages) {
                if number < pages.count, pages[number].columns != atlas.columns || pages[number].rows != atlas.rows {
                    pages[number].release()
                    pages[number] = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float)
                } else if number >= pages.count {
                    pages.append(Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float))
                }
                Shader.WebGPU.Pass.begin(pages[number], clear: .zero)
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
                Shader.WebGPU.Pass.end()
            }
        }

        /// Works out on the GPU the coverage of every shape of a picture over `width` by `height` pixels, reads it
        /// back, and holds each fill's to what the renderer in pure Swift works out for it: `landed` is called on
        /// a later turn of the page with how far apart the two are at worst and how many fills were held, or nil
        /// where the pixels could not be read. A stroke is drawn and not held: the renderer in pure Swift makes
        /// its outline another way, so the two differ by more than the coverage does.
        package mutating func covering(
            _ picture: Picture,
            width: Int,
            height: Int,
            landed: @escaping @Sendable ((worst: Float, held: Int)?) -> Void
        ) throws(Picture.Renderer.Error) {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            guard box.area > 0 else { throw .unsupported }
            let plan = try Picture.Renderer.Plan(picture, transform: .identity, studio: .dark, over: box)
            heap.reset(to: Ordinal(UInt(clamping: mark)))
            taken = [:]
            spare = [:]
            var all: [Picture.Renderer.WebGPU.Covered] = []
            var expected: [[Float]?] = []
            for command in plan.commands {
                guard case .shape(let shape, let sheet, let index) = command else { continue }
                let transform = plan.states[index].transform
                let reach = plan.reach(index, in: plan.sheets[sheet].box)
                var rest = try Self.covered(shape, transform, reach, binned: false)[...]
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
            let atlas = Picture.Renderer.WebGPU.Atlas(all, columns: width, rows: height)
            unsettle()
            try cover(atlas, onto: Array(atlas.pages.indices))
            let page = Picture.Renderer.CPU.Box(left: 0, top: 0, right: atlas.columns, bottom: atlas.rows)
            let words = page.area * Picture.Renderer.WebGPU.Canvas.words
            let place = try take(words: Swift.max(atlas.pages.count, 1) * words)
            for number in atlas.pages.indices {
                var bound = Picture.Renderer.WebGPU.Bound()
                bound.place(place + UInt32(number * words))
                bound.value(page.corners)
                try dispatch("lower", page.width, page.height, bound, textures: [pages[number]])
            }
            Shader.WebGPU.submit()
            let spots = atlas.spots
            let wanted = expected
            let columns = atlas.columns
            Shader.WebGPU.read(
                at: place,
                words: Cardinal(UInt(clamping: atlas.pages.count * words)),
                { words in
                    guard let words else { return landed(nil) }
                    let sums = Picture.Renderer.WebGPU.Canvas.pixels(words).map { $0.color.red + $0.color.green }
                    var worst: Float = 0
                    var held = 0
                    for (spot, expected) in zip(spots, wanted) {
                        guard let expected else { continue }
                        held += 1
                        guard let spot else {
                            worst = Swift.max(worst, expected.max() ?? 0)
                            continue
                        }
                        for row in 0..<spot.area.height {
                            for column in 0..<spot.area.width {
                                guard let number = spot.page else {
                                    worst = Swift.max(worst, abs(spot.share(column: column, row: row) - expected[row * spot.area.width + column]))
                                    continue
                                }
                                let winding = abs(sums[(number * page.height + spot.top + row) * columns + spot.left + column])
                                let share = spot.evenOdd ? abs(winding - 2 * (winding / 2).rounded(.toNearestOrEven)) : Swift.min(winding, 1)
                                worst = Swift.max(worst, abs(share - expected[row * spot.area.width + column]))
                            }
                        }
                    }
                    landed((worst, held))
                }
            )
        }
    }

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

    extension Picture.Renderer.WebGPU.Context {
        /// Runs a plan made for a canvas's box: every command in order, as commands for the GPU. A plan that holds
        /// sprites, a scene or a pane, which only the renderer in pure Swift draws yet, is refused.
        /// The canvas's pixels end on the heap, or stay in its texture where `settled` is false.
        mutating func run(
            _ plan: Picture.Renderer.Plan,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ covered: [(command: Int, covered: Picture.Renderer.WebGPU.Covered)],
            _ spots: [Picture.Renderer.WebGPU.Atlas.Spot?],
            settled: Bool = true
        ) throws(Picture.Renderer.Error) {
            var canvases = [Picture.Renderer.WebGPU.Canvas?](repeating: nil, count: plan.sheets.count)
            var masks = [(cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)?](repeating: nil, count: plan.clips.count)
            canvases[0] = canvas

            func mask(_ clipping: Picture.Renderer.Plan.Clipping) -> (cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)? {
                guard case .clip(let clip) = clipping else { return nil }
                return masks[clip]
            }
            func state(_ index: Int) -> Picture.Renderer.WebGPU.State {
                let state = plan.states[index]
                return .init(cpu: Picture.Renderer.CPU.State(transform: state.transform, mask: nil, studio: state.studio), mask: mask(state.clip)?.gpu)
            }

            var next = 0
            var place = 0
            while place < plan.commands.count {
                let command = plan.commands[place]
                place += 1
                switch command {
                case .shape(_, let sheet, let index):
                    while next < covered.count, covered[next].command == place - 1 {
                        let one = next
                        next += 1
                        guard let canvas = canvases[sheet], let spot = spots[one] else { continue }
                        try draw(covered[one].covered, spot, on: canvas, state(index))
                    }

                case .sprites, .scene, .pane, .layer:
                    throw .unsupported

                case .clip(let index):
                    let clip = plan.clips[index]
                    let made = try Picture.Renderer.CPU.Mask(clip, within: mask(clip.outer)?.cpu)
                    masks[index] = (made, Picture.Renderer.WebGPU.Mask(box: made.box, place: try take(made.values)))

                case .unclip(let index):
                    masks[index] = nil

                case .open(let index):
                    let sheet = plan.layers[index].content
                    canvases[sheet] = try blank(plan.sheets[sheet].box)

                case .step(let step):
                    guard let sheet = canvases[step.from] else { continue }
                    let box = plan.sheets[step.to].box
                    // WHY: Grains one after another over one box run in one kernel, four to a run.
                    var grains: [Picture.Effect.Grain] = []
                    var last = step
                    if case .grain(let grain) = step.effect {
                        grains.append(grain)
                        while place < plan.commands.count, case .step(let following) = plan.commands[place], following.layer == step.layer,
                            case .grain(let grain) = following.effect, plan.sheets[following.to].box == box
                        {
                            grains.append(grain)
                            last = following
                            place += 1
                        }
                    }
                    let made: Picture.Renderer.WebGPU.Canvas
                    if grains.isEmpty {
                        guard let inverse = Picture.Renderer.CPU.State(transform: step.transform, mask: nil).inverse else { continue }
                        let cpu = try Picture.Renderer.CPU.Step.steps(step.effect, step.transform, inverse)[step.ordinal]
                        made = try applied(cpu, step.effect, to: sheet, over: box, under: step.transform)
                    } else {
                        made = try grained(grains, sheet, over: box, under: step.transform)
                    }
                    if made.place != sheet.place { retire(sheet.place) }
                    canvases[step.from] = nil
                    canvases[last.to] = made

                case .composite(let index):
                    let layer = plan.layers[index]
                    guard let sheet = canvases[layer.result], let canvas = canvases[layer.onto] else { continue }
                    canvases[layer.result] = nil
                    let mask = mask(plan.states[layer.state].clip)?.gpu
                    // WHY: These four the GPU's blending does, so neither sheet goes to the heap. Multiply is two
                    // draws: the layer times the pixel with the pixel kept where the layer is clear, then the layer
                    // added where the pixel was clear.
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

    extension Picture.Renderer.WebGPU.Context {
        /// Puts a canvas's pixels into a texture of the canvas's size.
        mutating func raise(_ canvas: Picture.Renderer.WebGPU.Canvas, into texture: Shader.WebGPU.Texture) throws(Picture.Renderer.Error) {
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            try dispatch("raise", canvas.box.width, canvas.box.height, bound, textures: [texture])
        }

        /// A canvas over a box holding the pixels of a texture of the box's size.
        mutating func lowered(_ texture: Shader.WebGPU.Texture, over box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(box.corners)
            try dispatch("lower", box.width, box.height, bound, textures: [texture])
            return canvas
        }

        /// Puts a texture's pixels into a canvas of its size.
        mutating func lower(_ texture: Shader.WebGPU.Texture, into canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) {
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            try dispatch("lower", canvas.box.width, canvas.box.height, bound, textures: [texture])
        }

        /// A texture of a canvas's size that no canvas's pixels are in.
        mutating func spare(for box: Picture.Renderer.CPU.Box) -> Shader.WebGPU.Texture {
            pool[SIMD2(Int32(clamping: box.width), Int32(clamping: box.height))]?.popLast()
                ?? Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
        }

        /// The texture that holds a canvas's pixels: the one that holds them already, or one they are put into
        /// from the heap. Until `settle(_:)`, the texture holds the canvas's pixels and the heap does not.
        mutating func texture(of canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            emit(canvas.place)
            return try target(of: canvas)
        }

        /// The texture a canvas's pass draws into: the one that holds its pixels, or one they are put into from
        /// the heap. The draws that wait for the canvas are not in it yet.
        mutating func target(of canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            if let texture = sheets[canvas.place] ?? lasting[canvas.place] { return texture }
            let texture = spare(for: canvas.box)
            try raise(canvas, into: texture)
            sheets[canvas.place] = texture
            return texture
        }

        /// A canvas of transparent pixels over a box, whose pixels are in a texture from the start: its pass
        /// begins by clearing the texture.
        mutating func blank(_ box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            sheets[canvas.place] = spare(for: box)
            waiting[canvas.place] = .init(clear: .zero)
            return canvas
        }

        /// A canvas over a box whose pixels one stage draws into a texture, from the textures it is handed: no pixel
        /// goes to the heap or comes from it.
        mutating func staged(
            _ fragment: Swift.String,
            over box: Picture.Renderer.CPU.Box,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?]
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let canvas = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
            let texture = spare(for: box)
            sheets[canvas.place] = texture
            Shader.WebGPU.Pass.begin(texture, clear: .zero)
            try draw(.init(vertex: "whole", fragment: fragment), vertices: 3, bound, textures: textures)
            Shader.WebGPU.Pass.end()
            return canvas
        }

        /// A new texture over a box that one stage fills from what it is handed: a field of noise, kept by the
        /// one who asks for it.
        mutating func filled(
            _ fragment: Swift.String,
            over box: Picture.Renderer.CPU.Box,
            _ bound: Picture.Renderer.WebGPU.Bound
        ) throws(Picture.Renderer.Error) -> Shader.WebGPU.Texture {
            let texture = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
            Shader.WebGPU.Pass.begin(texture, clear: .zero)
            try draw(.init(vertex: "whole", fragment: fragment), vertices: 3, bound)
            Shader.WebGPU.Pass.end()
            return texture
        }

        /// Makes the pass of the draws that wait for the canvas at a place, in their order, and gives back the
        /// textures only they read. Nothing where none wait.
        mutating func emit(_ place: UInt32) {
            guard let one = waiting.removeValue(forKey: place) else { return }
            if let texture = sheets[place] ?? lasting[place], one.clear != nil || !one.draws.isEmpty {
                Shader.WebGPU.Pass.begin(texture, clear: one.clear)
                for draw in one.draws {
                    draw.stage.draw(vertices: Cardinal(UInt(clamping: draw.vertices)), instances: 1, bases: draw.bases, textures: draw.textures, within: draw.within)
                }
                Shader.WebGPU.Pass.end()
            }
            for texture in one.after { pooled(texture) }
        }

        /// Gives up every texture a canvas's pixels are in, and every draw that waits: they hold nothing of the
        /// picture drawn next.
        mutating func forget() {
            for place in Array(sheets.keys) { drop(place) }
            for one in waiting.values { for texture in one.after { pooled(texture) } }
            waiting = [:]
            for texture in spent { pooled(texture) }
            spent = []
        }

        /// Puts a texture that holds no canvas's pixels among those the next canvas of its size takes.
        mutating func pooled(_ texture: Shader.WebGPU.Texture) {
            pool[SIMD2(Int32(clamping: texture.columns), Int32(clamping: texture.rows)), default: []].append(texture)
        }

        /// Puts a canvas's pixels back on the heap, where every kernel reads them, and gives up its texture.
        /// Nothing where the heap holds them already.
        mutating func settle(_ canvas: Picture.Renderer.WebGPU.Canvas) throws(Picture.Renderer.Error) {
            emit(canvas.place)
            guard let texture = sheets[canvas.place] else { return }
            try lower(texture, into: canvas)
            drop(canvas.place)
        }

        /// Gives up the texture that holds the pixels of the canvas at a place, without keeping the pixels, and
        /// the draws that wait for it. A texture a waiting pass still reads is given back after that pass.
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

        /// The part of a canvas's texture that an area of raster space is, as a pass limits its drawing; nil
        /// where they do not meet.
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

        /// Draws with a stage into a canvas's texture, in the canvas's one pass, after every draw that waits for
        /// it already.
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

        /// Draws with a stage into the texture the pass now open draws into, after every command before it.
        mutating func draw(
            _ drawing: Picture.Renderer.WebGPU.Pipelines.Drawing,
            vertices: Int,
            instances: Int = 1,
            _ bound: Picture.Renderer.WebGPU.Bound,
            textures: [Shader.WebGPU.Texture?] = [],
            within area: SIMD4<Int32>? = nil
        ) throws(Picture.Renderer.Error) {
            let stage = try pipelines.stage(drawing)
            stage.draw(vertices: Cardinal(UInt(clamping: vertices)), instances: Cardinal(UInt(clamping: instances)), bases: try bases(bound), textures: textures, within: area)
        }

        /// Pixels sent the whole way a drawn picture goes: from the heap into a texture, drawn from it into a
        /// second texture moved by an offset, and from that back to the heap, where they are read. `landed` is
        /// called on a later turn of the page with the pixels, or nil where they could not be read.
        package mutating func carried(
            _ pixels: [Picture.Pixel],
            width: Int,
            height: Int,
            by offset: SIMD2<Float>,
            landed: @escaping @Sendable ([Picture.Pixel]?) -> Void
        ) throws(Picture.Renderer.Error) {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            guard box.area > 0, pixels.count == box.area else { throw .unsupported }
            heap.reset(to: Ordinal(UInt(clamping: mark)))
            taken = [:]
            spare = [:]
            let words = pixels.flatMap { pixel -> [UInt32] in
                let lanes = SIMD4<Float16>(pixel.lanes)
                return [UInt32(lanes.x.bitPattern) | UInt32(lanes.y.bitPattern) << 16, UInt32(lanes.z.bitPattern) | UInt32(lanes.w.bitPattern) << 16]
            }
            let source = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words))
            let first = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
            let second = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
            try raise(source, into: first)
            Shader.WebGPU.Pass.begin(second, clear: .zero)
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.value(SIMD4<Float>(offset.x, offset.y, 0, 0))
            try draw(.init(vertex: "whole", fragment: "shown"), vertices: 3, bound, textures: [first])
            Shader.WebGPU.Pass.end()
            let canvas = try lowered(second, over: box)
            first.release()
            second.release()
            Shader.WebGPU.submit()
            Shader.WebGPU.read(
                at: canvas.place,
                words: Cardinal(UInt(clamping: box.area * Picture.Renderer.WebGPU.Canvas.words)),
                { words in
                    landed(words.map(Picture.Renderer.WebGPU.Canvas.pixels))
                }
            )
        }
    }
#endif
