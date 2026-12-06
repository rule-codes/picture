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
            public init?(words: Int = 1 << 24) {
                var heap = Shader.WebGPU.Heap.init(words: Cardinal(UInt(clamping: words)))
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
            guard let last, let texture = sheets[last], let stage = try? pipelines.stage(.init(vertex: "whole", fragment: "presented", format: nil)) else { return false }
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
                    landed(try? Raster(width: width, height: height, pixels: Picture.Renderer.WebGPU.Canvas.pixels(words)))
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
                    landed(try? Raster(width: width, height: height, pixels: pixels))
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
#endif
