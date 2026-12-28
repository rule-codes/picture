#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct Atlas {
            let columns: Int
            let rows: Int
            var pages: [Page] = []
            var spots: [Spot?] = []
        }
    }

    extension Picture.Renderer.WebGPU.Atlas {

        init(_ covered: [Picture.Renderer.WebGPU.Covered], columns: Int, rows: Int) {
            self.columns = covered.reduce(Swift.max(columns, 1)) { Swift.max($0, $1.area.width) }
            self.rows = covered.reduce(Swift.max(rows, 1)) { Swift.max($0, $1.area.height) }
            var found: [Int: Spot] = [:]
            var page = Page()
            var opened = false
            var left = 0
            var top = 0
            var tall = 0
            for (index, one) in covered.enumerated().sorted(by: { $0.element.area.height > $1.element.area.height }) {
                let area = one.area
                let size = area.area
                guard size > 0 else { continue }
                if case .edges(let edges) = one.coverage, edges.ends.isEmpty { continue }
                if case .computed(let shares) = one.coverage, shares.count < size { continue }
                if let sides = one.sides {
                    found[index] = Spot(page: nil, left: 0, top: 0, area: area, evenOdd: false, sides: sides)
                    continue
                }
                if !opened || area.width > self.columns &- left {
                    top &+= tall
                    left = 0
                    tall = area.height
                }
                if !opened || area.height > self.rows &- top {
                    if opened { pages.append(page) }
                    page = Page()
                    opened = true
                    left = 0
                    top = 0
                    tall = area.height
                }
                let part = SIMD4<Int32>(Int32(clamping: left), Int32(clamping: top), Int32(clamping: area.width), Int32(clamping: area.height))
                switch one.coverage {
                case .edges(let edges):
                    page.ends += edges.ends
                    page.parts += edges.ends.map { _ in part }
                    found[index] = Spot(page: pages.count, left: left, top: top, area: area, evenOdd: edges.evenOdd)

                case .computed(let shares):
                    page.patches.append(part)
                    page.starts.append(Int32(clamping: page.values.count))
                    page.values += shares.prefix(size)
                    found[index] = Spot(page: pages.count, left: left, top: top, area: area, evenOdd: false)
                }
                left &+= area.width
            }
            if opened { pages.append(page) }
            spots = covered.indices.map { found[$0] }
        }

        func apart(_ words: [UInt32], from wanted: [[Float]?]) throws(Picture.Renderer.Error) -> (worst: Float, held: Int) {
            let sums = Picture.Renderer.WebGPU.Canvas.pixels(words).map { $0.color.red + $0.color.green }
            var worst: Float = 0
            var held = 0
            for (spot, expected) in zip(spots, wanted) {
                guard let expected else { continue }
                held += 1
                guard let spot else {
                    for share in expected { worst = Swift.max(worst, share) }
                    continue
                }
                var shares = expected.makeIterator()
                for row in stride(from: 0, to: spot.area.height, by: 1) {
                    for column in stride(from: 0, to: spot.area.width, by: 1) {
                        let wanted = shares.next() ?? 0
                        guard let number = spot.page else {
                            worst = Swift.max(worst, (spot.share(column: column, row: row) - wanted).magnitude)
                            continue
                        }
                        let index = (number &* rows &+ spot.top &+ row) &* columns &+ spot.left &+ column
                        let winding = try Picture.Renderer.WebGPU.element(index, of: sums).magnitude
                        let share = spot.evenOdd ? (winding - 2 * (winding / 2).rounded(.toNearestOrEven)).magnitude : Swift.min(winding, 1)
                        worst = Swift.max(worst, (share - wanted).magnitude)
                    }
                }
            }
            return (worst, held)
        }

        func judged(_ words: [UInt32]?, from wanted: [[Float]?]) -> (worst: Float, held: Int)? {
            guard let words else { return nil }
            do throws(Picture.Renderer.Error) {
                return try apart(words, from: wanted)
            } catch {
                return nil
            }
        }
    }
#endif
