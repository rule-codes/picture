#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Atlas {
        struct Spot {
            let page: Int?
            let left: Int
            let top: Int
            let area: Picture.Renderer.CPU.Box
            let evenOdd: Bool
            var sides: SIMD4<Float> = .zero
        }
    }

    extension Picture.Renderer.WebGPU.Atlas.Spot {
        var corner: SIMD4<Int32> { SIMD4(Int32(clamping: left), Int32(clamping: top), evenOdd ? 1 : 0, page == nil ? 1 : 0) }

        func on(_ pages: [Int]) throws(Picture.Renderer.Error) -> Self {
            guard let page else { return self }
            return Self(page: try Picture.Renderer.WebGPU.element(page, of: pages), left: left, top: top, area: area, evenOdd: evenOdd, sides: sides)
        }

        func share(column: Int, row: Int) -> Float {
            let x = Float(column)
            let y = Float(row)
            let across = Swift.min(Swift.max(sides.z - x, 0), 1) - Swift.min(Swift.max(sides.x - x, 0), 1)
            let down = Swift.min(Swift.max(sides.w - y, 0), 1) - Swift.min(Swift.max(sides.y - y, 0), 1)
            return across * down
        }
    }
#endif
