import Numeric
import Raster

extension Painter {
    /// Whether glass is the nearest thing at each fine point of a box.
    package struct Silhouette: Shader.Kernel {
        let target: Shader.Buffer<UInt8>
        let stage: Painter.Stage
        let glass: Painter.Facets
        let opaque: Painter.Facets
        let box: Painter.Box

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = arguments[0]
            stage = Painter.Stage(arguments, 1)
            glass = Painter.Facets(arguments, 2, stride: 6)
            opaque = Painter.Facets(arguments, 5, stride: 7)
            box = Painter.Box(arguments[8][0])
        }
    }
}

extension Painter.Silhouette {
    @inline(always)
    package func run(at place: Shader.Place) {
        let width = box.columns &* 2
        let column = Int32(bitPattern: place.column)
        let row = Int32(bitPattern: place.row)
        guard column < width, row < box.rows &* 2 else { return }
        target[row &* width &+ column] = inside(column, row) ? 1 : 0
    }

    @inline(always)
    func inside(_ column: Int32, _ row: Int32) -> Bool {
        let x = box.left &+ column / 2
        let y = box.top &+ row / 2
        let area = stage.area
        guard area.contains(x, y) else { return false }
        let left = Float(x &- area.left) + Float(column & 1) * 0.5
        let top = Float(y &- area.top) + Float(row & 1) * 0.5
        let tile = stage.tile(x, y)
        let farthest = stage.depth.x
        guard let depth = nearest(glass, tile, left, top), depth <= farthest else { return false }
        if let front = nearest(opaque, tile, left, top), front <= farthest, front <= depth { return false }
        return true
    }

    /// The depth of the nearest of a tile's triangles at a fine point.
    @inline(always)
    func nearest(_ facets: Painter.Facets, _ tile: Int32, _ left: Float, _ top: Float) -> Float? {
        var found = false
        var least = Float.infinity
        facets.visit(tile: tile, left: left, top: top, side: 0.5, fine: 1) { _, _, depth in
            if !found || depth < least {
                found = true
                least = depth
            }
        }
        return found ? least : nil
    }
}
