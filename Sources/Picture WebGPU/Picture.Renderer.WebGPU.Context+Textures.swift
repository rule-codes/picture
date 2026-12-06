#if WebGPU
    package import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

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
                ?? Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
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
            let texture = Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: box.width)), rows: Cardinal(UInt(clamping: box.height)))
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
            let first = Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
            let second = Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: width)), rows: Cardinal(UInt(clamping: height)))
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
