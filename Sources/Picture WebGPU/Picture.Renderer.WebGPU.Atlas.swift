#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// Where the coverage of every paint of a picture lies: each in a part of its own of a page, a texture of one
        /// number to a pixel that the GPU fills in one pass, every edge of every shape of the page drawn at once.
        ///
        /// A pixel of a part holds the shape's winding there, before its rule: what the edges that cross the
        /// pixel's row add up to, as two numbers whose sum it is. A paint whose coverage was worked out beforehand holds the coverage itself.
        struct Atlas {
            /// The columns and rows of every page.
            let columns: Int
            let rows: Int
            var pages: [Page] = []
            /// Where each paint's coverage lies, in the order the paints were given; nil for one that covers nothing.
            var spots: [Spot?] = []
        }
    }

    extension Picture.Renderer.WebGPU.Atlas {
        /// A part of a page: the page, the part's corner there, the area of raster space it holds, and the rule its
        /// windings are read by. A rectangle with level and upright sides has its sides and no part of a page.
        struct Spot {
            let page: Int?
            let left: Int
            let top: Int
            let area: Picture.Renderer.CPU.Box
            let evenOdd: Bool
            var sides: SIMD4<Float> = .zero

            /// The spot's corner on its page, whether its rule is even-odd, and whether it is a rectangle's, as a
            /// kernel reads them.
            var corner: SIMD4<Int32> { SIMD4(Int32(clamping: left), Int32(clamping: top), evenOdd ? 1 : 0, page == nil ? 1 : 0) }

            /// The spot on another page, by the page's number among a context's textures; a rectangle's as it is.
            func on(_ pages: [Int]) -> Self {
                guard let page else { return self }
                return Self(page: pages[page], left: left, top: top, area: area, evenOdd: evenOdd, sides: sides)
            }

            /// The share of a pixel of the area that a rectangle's sides cover, as `Shader.Winding` works it out.
            func share(column: Int, row: Int) -> Float {
                let x = Float(column)
                let y = Float(row)
                let across = Swift.min(Swift.max(sides.z - x, 0), 1) - Swift.min(Swift.max(sides.x - x, 0), 1)
                let down = Swift.min(Swift.max(sides.w - y, 0), 1) - Swift.min(Swift.max(sides.y - y, 0), 1)
                return across * down
            }
        }
    }

    extension Picture.Renderer.WebGPU.Atlas {
        /// What the GPU draws a page from: the ends of every edge with the part of its shape, and the parts whose
        /// values were worked out beforehand, with where each one's values begin.
        struct Page {
            var ends: [SIMD4<Float>] = []
            var parts: [SIMD4<Int32>] = []
            var patches: [SIMD4<Int32>] = []
            var starts: [Int32] = []
            var values: [Float] = []
        }

        /// The parts of paints laid on pages of at least so many columns and rows, the tallest first, in rows of
        /// parts from a page's top.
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
                let page = pages.count - 1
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
    }
#endif
