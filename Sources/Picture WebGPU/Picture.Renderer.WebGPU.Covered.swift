#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct Covered {
            var paint: Picture.Paint
            let area: Picture.Renderer.CPU.Box
            let coverage: Coverage
            var stroke = false
        }
    }

    extension Picture.Renderer.WebGPU.Covered {
        var sides: SIMD4<Float>? {
            guard case .edges(let edges) = coverage, edges.ends.count == 2 else { return nil }
            let first = edges.ends[0]
            let second = edges.ends[1]
            guard first.x == first.z, second.x == second.z, first.y == second.w, first.w == second.y, first.x != second.x else { return nil }
            return SIMD4(Swift.min(first.x, second.x), Swift.min(first.y, first.w), Swift.max(first.x, second.x), Swift.max(first.y, first.w))
        }
    }
#endif
