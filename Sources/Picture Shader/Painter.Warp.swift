import Matrix
import Numeric

extension Painter {
    /// An effect that reads its sheet elsewhere.
    package struct Warp: Shader.Kernel {
        let sheet: Painter.Sheet
        let target: Painter.Sheet
        /// What it does: 0 the three colours apart, 1 a mean toward a centre, 2 a weighted mean of scalings about a
        /// centre, 3 a swirl, 4 a kaleidoscope's fold, 5 its spokes and seams.
        let kind: SIMD4<Int32>
        let values: Shader.Buffer<SIMD4<Float>>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            sheet = Painter.Sheet(arguments[0], Painter.Box(arguments[1][0]))
            target = Painter.Sheet(arguments[2], Painter.Box(arguments[3][0]))
            kind = arguments[4][0]
            values = arguments[5]
        }
    }
}

extension Painter.Warp {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        let at = Point<2, Float>(x: Float(x) + 0.5, y: Float(y) + 0.5)
        let result: Painter.Pixel =
            switch kind.x {
            case 0: parted(at)
            case 1: zoomed(at)
            case 2: scaled(at)
            case 3: swirled(at)
            case 4: folded(at)
            default: seamed(at, sheet[x, y])
            }
        target[within: x, y] = result
    }

    /// The three colours read apart.
    @inline(always)
    func parted(_ at: Point<2, Float>) -> Painter.Pixel {
        let red = sheet.sample(at[0] - values[0].x, at[1] - values[0].y)
        let green = sheet.sample(at[0] - values[0].z, at[1] - values[0].w)
        let blue = sheet.sample(at[0] - values[1].x, at[1] - values[1].y)
        return Painter.Pixel(
            color: .init(red: red.color.red, green: green.color.green, blue: blue.color.blue),
            alpha: Swift.max(red.alpha, Swift.max(green.alpha, blue.alpha))
        )
    }

    /// The mean toward a centre.
    @inline(always)
    func zoomed(_ at: Point<2, Float>) -> Painter.Pixel {
        let centre = values[0]
        let across = at[0] - centre.x
        let down = at[1] - centre.y
        let far = (across * across + down * down).squareRoot() * abs(centre.z)
        let count = far.isFinite ? Int32(Swift.min(Swift.max(far.rounded(.up), 1), 4096)) : 1
        var sum = SIMD4<Float>.zero
        var step: Int32 = 0
        while step < count {
            let part = 1 - centre.z * ((Float(step) + 0.5) / Float(count))
            sum += sheet.sample(centre.x + across * part, centre.y + down * part).vector
            step &+= 1
        }
        return Painter.Pixel(sum / SIMD4(repeating: Float(count)))
    }

    /// The weighted mean of scalings about a centre.
    @inline(always)
    func scaled(_ at: Point<2, Float>) -> Painter.Pixel {
        let centre = values[0]
        var sum = SIMD4<Float>.zero
        var total: Float = 0
        var scale: Float = 1
        var step: Int32 = 0
        while step < kind.y {
            let read = sheet.sample(centre.x + (at[0] - centre.x) * scale, centre.y + (at[1] - centre.y) * scale)
            sum += SIMD4(repeating: scale) * read.vector
            total += scale
            scale *= centre.z
            step &+= 1
        }
        return Painter.Pixel(sum / SIMD4(repeating: total))
    }

    /// From raster space to the effect's, about its centre.
    @inline(always)
    var back: Matrix<2, 3, Float> { Matrix<2, 3, Float>(values[0], values[1]) }

    @inline(always)
    var forth: Matrix<2, 3, Float> { Matrix<2, 3, Float>(values[2], values[3]) }

    @inline(always)
    func swirled(_ at: Point<2, Float>) -> Painter.Pixel {
        let point = back(at[0], at[1])
        guard let moved = Painter.Effect.swirled(point[0], point[1], radius: values[4].x, angle: values[4].y) else {
            return sheet.sample(at[0], at[1])
        }
        let read = forth(moved.across, moved.down)
        return sheet.sample(read[0], read[1])
    }

    @inline(always)
    var rotation: Float { values[4].x }

    /// A kaleidoscope's fold: where a pixel's own wedge is read, leaving out taps that lie beyond the wedge.
    @inline(always)
    func folded(_ at: Point<2, Float>) -> Painter.Pixel {
        let segments = Int(values[4].y)
        var read = at
        if let place = place(at) {
            let mirrored = Painter.Effect.folded(radius: place.radius, within: place.within, sector: place.sector, rotation: rotation)
            read = forth(mirrored.across, mirrored.down)
        }
        let kept = Painter.Effect.folded(
            read[0],
            read[1],
            holds: { x, y in
                let point = back(x, y)
                guard let there = Painter.Effect.place(point[0], point[1], segments: segments, rotation: rotation) else { return true }
                return there.within <= there.sector / 2
            },
            value: { column, row in sheet[Int32(truncatingIfNeeded: column), Int32(truncatingIfNeeded: row)] },
            mixing: { $0.interpolated(to: $1, at: $2) }
        )
        return kept ?? sheet.sample(read[0], read[1])
    }

    /// Where a point of raster space lies among the kaleidoscope's sectors.
    @inline(always)
    func place(_ at: Point<2, Float>) -> (radius: Float, turned: Float, within: Float, sector: Float)? {
        let point = back(at[0], at[1])
        return Painter.Effect.place(point[0], point[1], segments: Int(values[4].y), rotation: rotation)
    }

    /// A kaleidoscope's spokes and seams over a pixel.
    @inline(always)
    func seamed(_ at: Point<2, Float>, _ pixel: Painter.Pixel) -> Painter.Pixel {
        let footprint = values[4].z
        let place = place(at)
        let point = back(at[0], at[1])
        let distance =
            place.map { Painter.Effect.mirror(radius: $0.radius, within: $0.within, sector: $0.sector) }
            ?? (point[0] * point[0] + point[1] * point[1]).squareRoot()
        var pixel = pixel
        if kind.y != 0 {
            let odd = place.map { $0.within >= $0.sector / 2 } ?? false
            pixel = pixel.interpolated(to: Painter.Pixel(values[5]), at: Painter.Effect.spoke(distance: distance, odd: odd, footprint: footprint))
        }
        if kind.z != 0 {
            let portion = Painter.Effect.seam(distance: distance, width: values[4].w, footprint: footprint)
            pixel = Painter.Pixel(values[6]).composited(over: pixel, coverage: portion)
        }
        return pixel
    }
}
