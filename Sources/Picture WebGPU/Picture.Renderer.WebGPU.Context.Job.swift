#if WebGPU
    import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        typealias Parts = Picture.Renderer.Parts
    }

    extension Picture.Renderer.WebGPU.Context {
        struct Job {
            let plan: Picture.Renderer.Plan
            let key: Picture.Renderer.CPU.Cache.Key
            let width: Int
            let height: Int
            let fine: Int
        }

        mutating func keep(_ plan: Picture.Renderer.Plan) throws(Picture.Renderer.Error) {
            heap.reset(to: Ordinal(UInt(clamping: mark)))
            taken = [:]
            spare = [:]
            parts = []
            var wanted: [(part: Picture.Image.Part, source: Picture.Image.Source, key: Picture.Renderer.CPU.Cache.Key)] = []
            var listed: Set<Picture.Renderer.CPU.Cache.Key> = []
            for command in plan.commands {
                guard case .shape(let shape, _, let state) = command else { continue }
                for paint in [shape.fill?.paint, shape.stroke?.paint] {
                    guard case .image(let image)? = paint, let (part, source) = Picture.Renderer.Parts.part(image) else { continue }
                    let key = Picture.Renderer.CPU.Cache.Key(source, under: plan.states[state].studio)
                    if listed.insert(key).inserted { wanted.append((part, source, key)) }
                }
            }
            let coming = wanted.filter { shown.contains($0.key) && kept[$0.key] == nil }
            shown = listed
            guard !coming.isEmpty else { return }
            if (mark - base) * 2 > Int(bitPattern: heap.capacity) {
                kept = [:]
                for texture in lasting.values { texture.release() }
                lasting = [:]
                mark = base
                heap.reset(to: Ordinal(UInt(clamping: base)))
            }
            var jobs: [Job] = []
            var queued: Set<Picture.Renderer.CPU.Cache.Key> = []
            for (part, source, key) in coming { try list(part, source, under: key.studio, &jobs, &queued) }
            try run(jobs, then: nil)
            let sheets = Dictionary(parts.map { ($0.key, $0.sheet) }, uniquingKeysWith: { first, _ in first })
            for (_, _, key) in coming {
                guard let sheet = sheets[key] else { continue }
                kept[key] = sheet
                let texture = Shader.WebGPU.Texture(columns: Cardinal(UInt(clamping: sheet.box.width)), rows: Cardinal(UInt(clamping: sheet.box.height)))
                try raise(sheet, into: texture)
                lasting[sheet.place] = texture
            }
            mark = Int(bitPattern: heap.top)
            taken = [:]
            spare = [:]
            parts = []
        }

        func sheet(of part: Picture.Image.Part, _ source: Picture.Image.Source, under studio: Picture.Studio) throws(Picture.Renderer.Error) -> Picture.Renderer.WebGPU.Canvas {
            let key = Picture.Renderer.CPU.Cache.Key(source, under: studio)
            if let held = kept[key] { return held }
            if let mine = parts.first(where: { $0.key == key }) { return mine.sheet }
            throw .unsupported
        }

        mutating func list(
            _ part: Picture.Image.Part,
            _ source: Picture.Image.Source,
            under studio: Picture.Studio,
            _ jobs: inout [Job],
            _ listed: inout Set<Picture.Renderer.CPU.Cache.Key>
        ) throws(Picture.Renderer.Error) {
            let key = Picture.Renderer.CPU.Cache.Key(source, under: studio)
            guard kept[key] == nil, !parts.contains(where: { $0.key == key }), listed.insert(key).inserted else { return }
            guard let size = Picture.Renderer.Parts.size(part) else { throw .unsupported }
            let left = part.rectangle.llx.underlying
            let top = part.rectangle.lly.underlying
            let fine = Picture.Renderer.Parts.fine(part)
            let zoom = part.scale * Double(fine)
            let moved = Picture.Transform(rows: [[zoom, 0, -left * zoom], [0, zoom, -top * zoom]])
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: size.width * fine, bottom: size.height * fine)
            let plan = try Picture.Renderer.Plan(part.picture, transform: moved, studio: studio, over: box)
            try list(before: plan, &jobs, &listed)
            jobs.append(Job(plan: plan, key: key, width: size.width, height: size.height, fine: fine))
        }

        mutating func list(
            before plan: Picture.Renderer.Plan,
            _ jobs: inout [Job],
            _ listed: inout Set<Picture.Renderer.CPU.Cache.Key>
        ) throws(Picture.Renderer.Error) {
            for command in plan.commands {
                guard case .shape(let shape, _, let index) = command else { continue }
                for paint in [shape.fill?.paint, shape.stroke?.paint] {
                    guard case .image(let image)? = paint else { continue }
                    guard let (part, source) = Picture.Renderer.Parts.part(image) else { throw .unsupported }
                    try list(part, source, under: plan.states[index].studio, &jobs, &listed)
                }
            }
        }

        mutating func run(
            _ jobs: [Job],
            then main: (plan: Picture.Renderer.Plan, canvas: Picture.Renderer.WebGPU.Canvas)?
        ) throws(Picture.Renderer.Error) {
            var plans = jobs.map(\.plan)
            if let main { plans.append(main.plan) }
            guard !plans.isEmpty else { return }
            var covered: [[(command: Int, covered: Picture.Renderer.WebGPU.Covered)]] = []
            var listed: [(covered: Picture.Renderer.WebGPU.Covered, name: Int, place: Int)] = []
            for plan in plans {
                let all = try self.covered(plan)
                covered.append(all.map { ($0.command, $0.covered) })
                listed += all.map { ($0.covered, $0.name, $0.place) }
            }
            let settled = try settled(listed, columns: main?.canvas.box.width ?? 1, rows: main?.canvas.box.height ?? 1)
            var first = 0
            for (number, plan) in plans.enumerated() {
                let spots = Array(settled[first..<first + covered[number].count])
                first += covered[number].count
                guard number < jobs.count else {
                    if let main { try run(plan, on: main.canvas, covered[number], spots, settled: false) }
                    continue
                }
                let job = jobs[number]
                var sheet = try canvas(plan.sheets[0].box)
                try run(plan, on: sheet, covered[number], spots)
                if job.fine > 1 {
                    let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: job.width, bottom: job.height)
                    let small = Picture.Renderer.WebGPU.Canvas(box: box, place: try take(words: box.area * Picture.Renderer.WebGPU.Canvas.words))
                    var bound = Picture.Renderer.WebGPU.Bound()
                    bound.place(sheet.place)
                    bound.value(sheet.box.corners)
                    bound.place(small.place)
                    bound.value(SIMD4<Int32>(0, 0, Int32(job.width), Int32(job.height)))
                    bound.value(SIMD2<Int32>(Int32(job.fine), Int32(job.fine)))
                    try dispatch("shrink", job.width, job.height, bound)
                    retire(sheet.place)
                    sheet = small
                }
                parts.append((job.key, sheet))
            }
        }

        mutating func paint(
            _ image: Picture.Image,
            _ spot: Picture.Renderer.WebGPU.Atlas.Spot,
            _ inverse: Picture.Transform,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ state: Picture.Renderer.WebGPU.State
        ) throws(Picture.Renderer.Error) {
            guard let (part, source) = Picture.Renderer.Parts.part(image), let back = Picture.Renderer.Parts.back(image, inverse) else { throw .unsupported }
            let sheet = try self.sheet(of: part, source, under: state.cpu.studio)
            let texture = try texture(of: sheet)
            let area = spot.area
            var bound = Picture.Renderer.WebGPU.Bound()
            bound.place(canvas.place)
            bound.value(canvas.box.corners)
            bound.value(area.corners)
            bound.place(empty)
            bound.place(state.mask?.place ?? empty)
            bound.value(state.mask?.box.corners ?? .zero)
            bound.value(Int32(state.mask == nil ? 0 : 1))
            bound.place(sheet.place)
            bound.value(sheet.box.corners)
            bound.value(SIMD4<Float>(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0))
            bound.value(SIMD4<Float>(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0))
            bound.value(spot.corner)
            bound.value(spot.sides)
            guard let within = Self.within(area, of: canvas) else { return }
            try draw(.init(vertex: "whole", fragment: "print", blend: .over), vertices: 3, bound, textures: [pages[spot.page ?? 0], texture], within: within, on: canvas)
        }
    }
#endif
