import Attenuation
import Numeric
import Raster

extension Painter {
    /// The nearest triangle at each of a pixel's sixteen points, and its depth there, each kept apart by its numbers.
    struct Hits {
        var triangles: Shader.Local<16, Int32>
        var depths: Shader.Local<16, Float>
    }
}

extension Painter.Hits {
    /// The nearest of a tile's triangles over a pixel at a corner.
    @inline(always)
    init(_ facets: Painter.Facets, tile: Int32, left: Float, top: Float, numbers: (Int32, Int32) = (0, 1)) {
        triangles = Shader.Local(numbers.0)
        depths = Shader.Local(numbers.1)
        var point: Int32 = 0
        while point < 16 {
            triangles[point] = -1
            depths[point] = .infinity
            point &+= 1
        }
        facets.visit(tile: tile, left: left, top: top, side: 1, fine: 4) { point, triangle, depth in
            if triangles[point] < 0 || depth < depths[point] {
                triangles[point] = triangle
                depths[point] = depth
            }
        }
    }

    @inline(always)
    static func point(_ point: Int32, _ left: Float, _ top: Float) -> (x: Float, y: Float) {
        (left + (Float(point % 4) + 0.5) * 0.25, top + (Float(point / 4) + 0.5) * 0.25)
    }
}
