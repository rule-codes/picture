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
            spots = [Spot?](repeating: nil, count: covered.count)
            var left = 0
            var top = 0
            var tall = 0
            for index in covered.indices.sorted(by: { covered[$0].area.height > covered[$1].area.height }) {
                let one = covered[index]
                let area = one.area
                guard area.area > 0 else { continue }
                if case .edges(let edges) = one.coverage, edges.ends.isEmpty { continue }
                if case .computed(let shares) = one.coverage, shares.count < area.area { continue }
                if let sides = one.sides {
                    spots[index] = Spot(page: nil, left: 0, top: 0, area: area, evenOdd: false, sides: sides)
                    continue
                }
                if pages.isEmpty || left + area.width > self.columns {
                    top += pages.isEmpty ? 0 : tall
                    left = 0
                    tall = area.height
                    if pages.isEmpty || top + tall > self.rows {
                        pages.append(Page())
                        top = 0
                    }
                } else if top + area.height > self.rows {
                    pages.append(Page())
                    left = 0
                    top = 0
                    tall = area.height
                }
                let page = pages.endIndex - 1
                let part = SIMD4<Int32>(Int32(clamping: left), Int32(clamping: top), Int32(clamping: area.width), Int32(clamping: area.height))
                switch one.coverage {
                case .edges(let edges):
                    pages[page].ends += edges.ends
                    pages[page].parts += [SIMD4<Int32>](repeating: part, count: edges.ends.count)
                    spots[index] = Spot(page: page, left: left, top: top, area: area, evenOdd: edges.evenOdd)

                case .computed(let shares):
                    pages[page].patches.append(part)
                    pages[page].starts.append(Int32(clamping: pages[page].values.count))
                    pages[page].values += shares.prefix(area.area)
                    spots[index] = Spot(page: page, left: left, top: top, area: area, evenOdd: false)
                }
                left += area.width
            }
        }

        func apart(_ words: [UInt32], from wanted: [[Float]?]) -> (worst: Float, held: Int) {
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
                for row in 0..<spot.area.height {
                    for column in 0..<spot.area.width {
                        guard let number = spot.page else {
                            worst = Swift.max(worst, abs(spot.share(column: column, row: row) - expected[row * spot.area.width + column]))
                            continue
                        }
                        let winding = abs(sums[(number * rows + spot.top + row) * columns + spot.left + column])
                        let share = spot.evenOdd ? abs(winding - 2 * (winding / 2).rounded(.toNearestOrEven)) : Swift.min(winding, 1)
                        worst = Swift.max(worst, abs(share - expected[row * spot.area.width + column]))
                    }
                }
            }
            return (worst, held)
        }
    }
#endif
