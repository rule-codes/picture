#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// What one paint of a shape puts down: the paint, the area of raster space it reaches, and its share of each
        /// pixel there, as edges the GPU works the coverage out from, or worked out on the CPU beforehand for a
        /// stroke the edges do not take.
        struct Covered {
            var paint: Picture.Paint
            let area: Picture.Renderer.CPU.Box
            let coverage: Coverage
            /// Whether the paint is the shape's stroke's, and not its fill's.
            var stroke = false
        }
    }

    extension Picture.Renderer.WebGPU.Covered {
        /// The sides of the shape in pixels counted from the area's corner, left, top, right and bottom, where the
        /// shape is a rectangle with level and upright sides: its edges are two upright ones of one height that
        /// run opposite ways, since a level edge is left out. Its coverage needs no page of an atlas.
        var sides: SIMD4<Float>? {
            guard case .edges(let edges) = coverage, edges.ends.count == 2 else { return nil }
            let first = edges.ends[0]
            let second = edges.ends[1]
            guard first.x == first.z, second.x == second.z, first.y == second.w, first.w == second.y, first.x != second.x else { return nil }
            return SIMD4(Swift.min(first.x, second.x), Swift.min(first.y, first.w), Swift.max(first.x, second.x), Swift.max(first.y, first.w))
        }

        enum Coverage {
            case computed([Float])
            case edges(Picture.Renderer.Edges)
        }
    }
#endif
