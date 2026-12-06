import Attenuation
import Numeric
import Raster

extension Painter {
    /// A scene's opaque models over what is behind, the mean of each pixel's points.
    package struct Staged: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let facets: Painter.Facets
        /// Each shade's lamp and sheen.
        let shades: Shader.Buffer<SIMD4<Float>>
        let bounds: Shader.Buffer<Float>
        let reciprocals: Shader.Buffer<Float>
        let stops: Shader.Buffer<SIMD4<Float>>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 9)
            facets = Painter.Facets(arguments, 2, stride: 7)
            shades = arguments[5]
            bounds = arguments[6]
            reciprocals = arguments[7]
            stops = arguments[8]
        }
    }
}

extension Painter.Staged {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = stage.area.pixel(place) else { return }
        let left = Float(Int32(bitPattern: place.column))
        let top = Float(Int32(bitPattern: place.row))
        let hits = Painter.Hits(facets, tile: stage.tile(x, y), left: left, top: top)
        let farthest = stage.depth.x
        canvas.update(x, y) { old in
            var sum = SIMD4<Float>.zero
            var any = false
            var point: Int32 = 0
            while point < 16 {
                let triangle = hits.triangles[point]
                let depth = hits.depths[point]
                if triangle < 0 || !(depth <= farthest) {
                    sum += old.vector
                } else {
                    any = true
                    let at = Painter.Hits.point(point, left, top)
                    sum += stage.hazed(color(triangle, at.x, at.y), depth: depth).composited(over: old).vector
                }
                point &+= 1
            }
            return any ? Painter.Pixel(sum / SIMD4(repeating: 16)) : old
        }
    }

    /// A triangle's colour at a point: its own, or its shade's at how much light falls there.
    @inline(always)
    func color(_ triangle: Int32, _ x: Float, _ y: Float) -> Painter.Pixel {
        let shade = Int32(facets.row(triangle, 3).w)
        guard shade >= 0 else { return Painter.Pixel(facets.row(triangle, 6)) }
        let lamp = shades[2 &* shade]
        let sheen = shades[2 &* shade &+ 1]
        var light: Float = 0
        if let weights = facets.weights(triangle, x, y), let shares = facets.shares(triangle, weights) {
            var normal = Painter.Facets.mixed(shares, facets.row(triangle, 3), facets.row(triangle, 4), facets.row(triangle, 5))
            let reach = (normal.x * normal.x + normal.y * normal.y + normal.z * normal.z).squareRoot()
            if reach > 0, reach.isFinite {
                normal *= SIMD4(repeating: (normal.z < 0 ? -1 : 1) / reach)
                if lamp.w > 0 { light = Swift.max((normal.x * lamp.x + normal.y * lamp.y + normal.z * lamp.z) / lamp.w, 0) }
                let edge = 1 - Swift.min(Swift.max(normal.z, 0), 1)
                light += sheen.x * (edge > 0 ? Shader.Math.pow(edge, sheen.y) : sheen.y == 0 ? 1 : 0)
            }
        }
        return Painter.Stops(bounds: bounds, reciprocals: reciprocals, pixels: stops, start: Int32(sheen.z), count: Int32(sheen.w))
            .pixel(at: light)
    }
}
