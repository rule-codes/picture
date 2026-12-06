#if WebGPU
    import Picture
    import Picture_CPU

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
#endif
