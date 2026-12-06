#if WebGPU
    package import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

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
                    numbers.append(read.count - 1)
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
            if pages.isEmpty { pages.append(Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float)) }
            for (number, page) in zip(numbers, atlas.pages) {
                if number < pages.count, pages[number].columns != atlas.columns || pages[number].rows != atlas.rows {
                    pages[number].release()
                    pages[number] = Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float)
                } else if number >= pages.count {
                    pages.append(Shader.WebGPU.Texture.init(columns: Cardinal(UInt(clamping: atlas.columns)), rows: Cardinal(UInt(clamping: atlas.rows)), format: .rg16float))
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
#endif
