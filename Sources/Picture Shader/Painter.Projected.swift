import Matrix
import Numeric

extension Painter {
    /// An image's sheet put on a shape through a map in perspective, read beyond its edge as the image says: 0 one
    /// colour, 1 its nearest pixel, 2 again from the other side, 3 mirrored.
    package struct Projected: Shader.Kernel {
        let canvas: Painter.Canvas
        let area: Painter.Box
        let coverage: Shader.Buffer<Float>
        let edge: Int32
        let sheet: Painter.Sheet
        let map: Shader.Buffer<SIMD4<Float>>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD2<Int32> = arguments[6][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[4], Painter.Box(arguments[5][0])),
                modes.x != 0
            )
            area = Painter.Box(arguments[2][0])
            coverage = arguments[3]
            edge = modes.y
            sheet = Painter.Sheet(arguments[7], Painter.Box(arguments[8][0]))
            map = arguments[9]
        }
    }
}

extension Painter.Projected {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = area.pixel(place) else { return }
        let covered = coverage[area.index(x, y)]
        guard covered > 0 else { return }
        let column = Float(Int32(bitPattern: place.column))
        let row = Float(Int32(bitPattern: place.row))
        @inline(always)
        func dot(_ place: Int32) -> Float {
            let line = map[place]
            return line.x * column + line.y * row + line.z * 1
        }
        let w = dot(2)
        let u = dot(0) / w - 0.5
        let v = dot(1) / w - 0.5
        var source = Painter.Pixel.transparent
        if u.isFinite, v.isFinite {
            let across = Swift.min(Swift.max(u, -1e8), 1e8)
            let down = Swift.min(Swift.max(v, -1e8), 1e8)
            let left = across.rounded(.down)
            let top = down.rounded(.down)
            @inline(always)
            func line(_ step: Int32) -> Painter.Pixel {
                pixel(Int32(left), Int32(top) &+ step).interpolated(to: pixel(Int32(left) &+ 1, Int32(top) &+ step), at: across - left)
            }
            source = line(0).interpolated(to: line(1), at: down - top)
        }
        canvas.update(x, y) { source.composited(over: $0, coverage: covered) }
    }

    /// The sheet's pixel at a place, beyond its edge as the image says.
    @inline(always)
    func pixel(_ column: Int32, _ row: Int32) -> Painter.Pixel {
        let columns = sheet.box.columns
        let rows = sheet.box.rows
        if edge == 0, column < 0 || row < 0 || column >= columns || row >= rows { return Painter.Pixel(map[3]) }
        return Painter.Pixel(sheet.pixels[Self.held(row, rows, edge) &* columns &+ Self.held(column, columns, edge)])
    }

    @inline(never)
    private static func held(_ place: Int32, _ count: Int32, _ edge: Int32) -> Int32 {
        switch edge {
        case 2: return (place % count &+ count) % count

        case 3:
            let period = 2 &* count
            let within = (place % period &+ period) % period
            return within < count ? within : period &- 1 &- within

        default: return Swift.min(Swift.max(place, 0), count &- 1)
        }
    }
}
