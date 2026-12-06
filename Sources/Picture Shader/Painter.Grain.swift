import Matrix

extension Painter {
    /// Grains applied in turn to each pixel of a sheet.
    package struct Grain: Shader.Kernel {
        let box: Painter.Box
        let sheet: Painter.Sheet
        /// From raster space to the plane.
        let map: Matrix<2, 3, Float>
        /// Each grain's cell size and amount.
        let shapes: Shader.Buffer<SIMD4<Float>>
        let seeds: Shader.Buffer<SIMD2<UInt64>>
        let count: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            box = Painter.Box(arguments[1][0])
            sheet = Painter.Sheet(arguments[0], box)
            map = Matrix<2, 3, Float>(arguments[2][0], arguments[3][0])
            shapes = arguments[4]
            seeds = arguments[5]
            count = arguments[6][0]
        }
    }
}

extension Painter.Grain {
    /// A pixel changed by the grain of a cell size, an amount and a seed at a point.
    @inline(always)
    package static func pixel(
        _ pixel: W3C.Compositing.Premultiplied<Float>,
        at point: Point<2, Float>,
        size: Float,
        amount: Float,
        seed: Threefry.Key
    ) -> W3C.Compositing.Premultiplied<Float> {
        let share = Noise<2, Float>.Grain(seed: seed).share(at: Point(x: point[0] / size, y: point[1] / size))
        return Noise<2, Float>.Grain.pixel(pixel, change: amount * share)
    }

    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = box.pixel(place) else { return }
        let point = map.centre(x, y)
        var pixel = sheet[within: x, y]
        // WHY: Each of up to four grains read at a place known beforehand.
        @inline(always)
        func grain(_ which: Int32) {
            guard which < count else { return }
            let shape = shapes[which]
            let seed = seeds[which]
            pixel = Self.pixel(pixel, at: point, size: shape.x, amount: shape.y, seed: Threefry.Key(seed.x, seed.y))
        }
        grain(0)
        grain(1)
        grain(2)
        grain(3)
        sheet[within: x, y] = pixel
    }
}
