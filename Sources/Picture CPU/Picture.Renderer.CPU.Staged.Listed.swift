#if CPU
    import Bounding
    import Color_Standard
    import Picture

    extension Picture.Renderer.CPU.Staged {
        /// Triangles and, for each tile of the area in row order, which of them can reach it.
        package struct Listed {
            package var rows: [SIMD4<Float>] = []
            package var offsets: [Int32] = []
            package var numbers: [Int32] = []
        }
    }

    extension Picture.Renderer.CPU.Staged.Listed {
        package var isEmpty: Bool { rows.isEmpty }

        mutating func list(_ tiles: [(tile: Picture.Renderer.CPU.Box, triangles: [Int])]) {
            offsets = [0]
            for (_, triangles) in tiles {
                for number in triangles { numbers.append(Int32(clamping: number)) }
                offsets.append(Int32(clamping: numbers.count))
            }
        }
    }
#endif
