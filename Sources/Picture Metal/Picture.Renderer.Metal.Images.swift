#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        struct Images {
            var held: [Int: Held] = [:]
            var kept: __CacheSpans<Key, Entry>
            var next = 0
            var sent = 0
            var turn = 0

            init(bound: Int = 1 << 30) {
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound / 2, 1))))
            }
        }
    }

    extension Picture.Renderer.Metal.Images {
        typealias Key = Picture.Renderer.CPU.Cache.Key
    }

    extension Picture.Renderer.Metal.Images {
        static let span = 24

        static let lanes = 4

        static var pixels: Int { Picture.Renderer.Parts.pixels }

        static func part(_ image: Picture.Image) -> (part: Picture.Image.Part, source: Picture.Image.Source)? {
            Picture.Renderer.Parts.part(image)
        }

        static func size(_ part: Picture.Image.Part) -> (width: Int, height: Int)? {
            Picture.Renderer.Parts.size(part)
        }

        static func fine(_ part: Picture.Image.Part) -> Int { Picture.Renderer.Parts.fine(part) }

        static func back(_ image: Picture.Image, _ inverse: Picture.Transform) -> Picture.Transform? {
            Picture.Renderer.Parts.back(image, inverse)
        }

        static func projection(_ image: Picture.Image, _ inverse: Picture.Transform, from box: Picture.Renderer.CPU.Box) -> Matrix<3, 3, Double>? {
            let moved = inverse.multiplied(by: Picture.Transform(rows: [[1, 0, Double(box.left) + 0.5], [0, 1, Double(box.top) + 0.5]]))
            do throws(Matrix<3, 3, Double>.Error) {
                return try image.placement.inverted().multiplied(by: Matrix<3, 3, Double>(moved))
            } catch {
                return nil
            }
        }

        mutating func entry(_ key: Key) -> Entry? {
            guard let found = kept.value(for: key), found.finish.failure == nil else { return nil }
            return found
        }

        mutating func use(_ key: Key, after: [Picture.Renderer.Metal.Finish]) -> (held: Int, sheet: Picture.Renderer.Metal.Canvas)? {
            guard let found = entry(key), after.contains(where: { $0 === found.finish }), var sheet = held[found.held] else { return nil }
            sheet.uses += 1
            held[found.held] = sheet
            return (found.held, sheet.sheet)
        }

        var released: Int { held.values.reduce(0) { $1.released ? $0 + $1.sheet.buffer.length : $0 } }

        mutating func finished(_ used: [Int], _ pool: inout Shader.Metal.Pool) {
            for number in used {
                guard var kept = held[number] else { continue }
                kept.uses -= 1
                if kept.released, kept.uses == 0 {
                    held[number] = nil
                    pool.give(Shader.Metal.Pool.Sheet(buffer: kept.sheet.buffer))
                } else {
                    held[number] = kept
                }
            }
        }

        mutating func release(_ number: Int, _ pool: inout Shader.Metal.Pool) {
            guard var kept = held[number] else { return }
            kept.released = true
            if kept.uses == 0 {
                held[number] = nil
                pool.give(Shader.Metal.Pool.Sheet(buffer: kept.sheet.buffer))
            } else {
                held[number] = kept
            }
        }

        mutating func publish(
            _ drawn: [(key: Key, sheet: Picture.Renderer.Metal.Canvas)],
            finish: Picture.Renderer.Metal.Finish,
            _ pool: inout Shader.Metal.Pool
        ) -> [Int] {
            var made: [Int] = []
            for (key, sheet) in drawn {
                if let earlier = kept.value(for: key) { release(earlier.held, &pool) }
                let place = next
                next += 1
                held[place] = Held(sheet: sheet)
                let entry = Entry(held: place, finish: finish)
                for old in kept.keep(entry, for: key, cost: Cardinal(UInt(sheet.buffer.length))).values { release(old.held, &pool) }
                made.append(place)
            }
            sent += 1
            guard sent >= Self.span else { return made }
            for old in kept.turn().values { release(old.held, &pool) }
            sent = 0
            return made
        }

        static func parts(
            of picture: Picture,
            under studio: Picture.Studio,
            _ transform: Picture.Transform,
            in box: Picture.Renderer.CPU.Box,
            _ body: (Picture.Image.Part, Picture.Image.Source, Picture.Studio) -> Void
        ) {
            for element in picture.elements {
                switch element {
                case .shape(let shape):
                    var found: [(Picture.Image.Part, Picture.Image.Source)] = []
                    if case .image(let image) = shape.fill?.paint, let part = part(image) { found.append(part) }
                    if case .image(let image) = shape.stroke?.paint, let part = part(image) { found.append(part) }
                    guard !found.isEmpty else { continue }
                    let reach = Picture.Renderer.CPU.Canvas.bounds(of: shape.path.transformed(by: transform)).expanded(2, 2)
                    guard shape.stroke != nil || reach.intersection(box).area > 0 else { continue }
                    for (part, source) in found { body(part, source, studio) }

                case .group(let group): parts(of: group.content, under: group.studio ?? studio, transform.multiplied(by: group.transform), in: box, body)
                case .layer(let layer): parts(of: layer.content, under: studio, transform, in: box, body)
                case .sprites, .scene, .pane: break
                }
            }
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        mutating func resolve(_ picture: Picture, under studio: Picture.Studio, in box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) {
            var wanted: [(part: Picture.Image.Part, key: Picture.Renderer.Metal.Images.Key)] = []
            var listed: Set<Picture.Renderer.Metal.Images.Key> = []
            Picture.Renderer.Metal.Images.parts(of: picture, under: studio, .identity, in: box) { part, source, studio in
                let key = Picture.Renderer.Metal.Images.Key(source, under: studio)
                if listed.insert(key).inserted { wanted.append((part, key)) }
            }
            guard !wanted.isEmpty else { return }
            let missing = wanted.filter { stores.images.entry($0.key) == nil }
            if !missing.isEmpty {
                let lane = setup.lanes[stores.images.turn % setup.lanes.count]
                stores.images.turn += 1
                guard let commands = lane.makeCommandBuffer() else { throw .device(.init("makeCommandBuffer()")) }
                var lent = Picture.Renderer.Metal.Stores()
                swap(&lent, &stores)
                var inner = Picture.Renderer.Metal.Drawing(setup, empty, stores: lent, on: lane, commands, done: done)
                inner.resolving = true
                do throws(Picture.Renderer.Error) {
                    for (part, key) in missing { _ = try inner.drawn(part, key) }
                    let drawn = inner.drawnImages
                    inner.drawnImages = []
                    let sent = try inner.commit()
                    let made = inner.stores.images.publish(drawn, finish: sent.finish, &inner.stores.pool)
                    inner.stores.flights[sent.flight]?.reading += made
                } catch {
                    inner.abandon()
                    stores = inner.finish()
                    throw error
                }
                stores = inner.finish()
            }
            var present = Set(after.map(ObjectIdentifier.init))
            for (_, key) in wanted {
                guard let entry = stores.images.entry(key), present.insert(ObjectIdentifier(entry.finish)).inserted else { continue }
                after.append(entry.finish)
            }
        }

        mutating func sheet(of part: Picture.Image.Part, _ source: Picture.Image.Source, under studio: Picture.Studio) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let key = Picture.Renderer.Metal.Images.Key(source, under: studio)
            if let mine = drawnImages.first(where: { $0.key == key }) { return mine.sheet }
            if let held = stores.images.use(key, after: after) {
                reading.append(held.held)
                return held.sheet
            }
            return try drawn(part, key)
        }

        mutating func drawn(_ part: Picture.Image.Part, _ key: Picture.Renderer.Metal.Images.Key) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            guard let size = Picture.Renderer.Metal.Images.size(part) else { throw .unsupported }
            let left = part.rectangle.llx.underlying
            let top = part.rectangle.lly.underlying
            let fine = Picture.Renderer.Metal.Images.fine(part)
            let zoom = part.scale * Double(fine)
            let moved = Picture.Transform(rows: [[zoom, 0, -left * zoom], [0, zoom, -top * zoom]])
            let resolved = try self.resolved(part.picture, under: key.studio)
            let sheet = try canvas(Picture.Renderer.CPU.Box(left: 0, top: 0, right: size.width * fine, bottom: size.height * fine))
            let state = Picture.Renderer.CPU.State(transform: moved, mask: nil, studio: key.studio)
            try draw(resolved, on: sheet, State(cpu: state, mask: nil), beneath: [])
            guard fine > 1 else {
                drawnImages.append((key, sheet))
                return sheet
            }
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: size.width, bottom: size.height)
            let small = Picture.Renderer.Metal.Canvas(box: box, buffer: try buffer(box.area * Picture.Renderer.Metal.Canvas.stride))
            var sheetBox = sheet.corners
            var grid = SIMD4<Int32>(0, 0, Int32(size.width), Int32(size.height))
            var factor = SIMD2<Int32>(Int32(fine), Int32(fine))
            try Self.dispatch(encoding(), held == nil, gpu.shrink, size.width, size.height) { encoder in
                encoder.setBuffer(sheet.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 1)
                encoder.setBuffer(small.buffer, offset: 0, index: 2)
                unsafe encoder.setBytes(&grid, length: 16, index: 3)
                unsafe encoder.setBytes(&factor, length: 8, index: 4)
            }
            retire(sheet.buffer)
            drawnImages.append((key, small))
            return small
        }

        mutating func paint(
            _ image: Picture.Image,
            _ coverage: any MTLBuffer,
            _ area: Picture.Renderer.CPU.Box,
            _ inverse: Picture.Transform,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State
        ) throws(Picture.Renderer.Error) {
            guard let (part, source) = Picture.Renderer.Metal.Images.part(image) else { return }
            guard let back = Picture.Renderer.Metal.Images.back(image, inverse) else {
                try project(image, part, source, coverage, area, inverse, on: canvas, state)
                return
            }
            let sheet = try self.sheet(of: part, source, under: state.cpu.studio)
            var canvasBox = canvas.corners
            var areaBox = Picture.Renderer.Metal.Canvas.corners(area)
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            var sheetBox = sheet.corners
            var masked = Int32(state.mask == nil ? 0 : 1)
            var across = SIMD4<Float>(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0)
            var down = SIMD4<Float>(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0)
            try Self.dispatch(encoding(), held == nil, gpu.pictured, area.width, area.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&areaBox, length: 16, index: 2)
                encoder.setBuffer(coverage, offset: 0, index: 3)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 4)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 5)
                unsafe encoder.setBytes(&masked, length: 4, index: 6)
                encoder.setBuffer(sheet.buffer, offset: 0, index: 7)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 8)
                unsafe encoder.setBytes(&across, length: 16, index: 9)
                unsafe encoder.setBytes(&down, length: 16, index: 10)
            }
        }

        mutating func project(
            _ image: Picture.Image,
            _ part: Picture.Image.Part,
            _ source: Picture.Image.Source,
            _ coverage: any MTLBuffer,
            _ area: Picture.Renderer.CPU.Box,
            _ inverse: Picture.Transform,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State
        ) throws(Picture.Renderer.Error) {
            guard let map = Picture.Renderer.Metal.Images.projection(image, inverse, from: area) else { return }
            let sheet = try self.sheet(of: part, source, under: state.cpu.studio)
            var canvasBox = canvas.corners
            var areaBox = Picture.Renderer.Metal.Canvas.corners(area)
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            var sheetBox = sheet.corners
            var modes = SIMD2<Int32>(state.mask == nil ? 0 : 1, 0)
            var values: [SIMD4<Float>] = (0..<3).map { row in SIMD4(Float(map.rows[row][0]), Float(map.rows[row][1]), Float(map.rows[row][2]), 0) } + [.zero]
            switch image.edge {
            case .constant(let pixel): values[3] = Self.lanes(pixel)
            case .extend: modes.y = 1
            case .wrap: modes.y = 2
            case .mirror: modes.y = 3
            }
            try Self.dispatch(encoding(), held == nil, gpu.projected, area.width, area.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&areaBox, length: 16, index: 2)
                encoder.setBuffer(coverage, offset: 0, index: 3)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 4)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 5)
                unsafe encoder.setBytes(&modes, length: 8, index: 6)
                encoder.setBuffer(sheet.buffer, offset: 0, index: 7)
                unsafe encoder.setBytes(&sheetBox, length: 16, index: 8)
                values.withUnsafeBytes { bytes in
                    guard let base = bytes.baseAddress else { return }
                    unsafe encoder.setBytes(base, length: bytes.count, index: 9)
                }
            }
        }
    }
#endif
