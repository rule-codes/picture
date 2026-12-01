import Matrix

extension Shader {
    /// A layer put onto the canvas without a sheet of its own: at each pixel its children are put one over another
    /// from transparent, the layer's grains are applied, and the result is put down as `Composite` puts a sheet.
    package struct Resolve: Shader.Kernel {
        let arguments: Shader.Arguments
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let count: Int32
        let parent: Shader.Child

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            self.arguments = arguments
            let frame: Shader.Buffer<SIMD4<Int32>> = arguments[2]
            let shape = frame[3]
            canvas = Shader.Canvas(
                Shader.Sheet(arguments[0], Shader.Box(frame[0])),
                clip: Shader.Coverage(arguments[1], Shader.Box(frame[2])),
                shape.y != 0
            )
            visit = Shader.Box(frame[1])
            count = shape.x
            parent = Shader.Child(arguments, 3)
        }
    }
}

extension Shader.Resolve {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        var pixel = Shader.Pixel.transparent
        if parent.box.contains(x, y) {
            pixel = put(0, over: pixel, x, y)
            pixel = put(1, over: pixel, x, y)
            pixel = put(2, over: pixel, x, y)
            pixel = put(3, over: pixel, x, y)
            pixel = put(4, over: pixel, x, y)
            pixel = put(5, over: pixel, x, y)
            pixel = put(6, over: pixel, x, y)
            pixel = put(7, over: pixel, x, y)
            pixel = parent.grained(pixel, x, y)
        }
        canvas.put(pixel, x, y, parent.mode)
    }

    /// A child over what lies under it, when there are that many.
    @inline(always)
    func put(_ number: Int32, over under: Shader.Pixel, _ x: Int32, _ y: Int32) -> Shader.Pixel {
        guard count > number else { return under }
        return Shader.Child(arguments, 4, number: number)
            .put(over: under, arguments[5 &+ number], veil: arguments[13 &+ number], cover: arguments[21 &+ number], x, y)
    }
}
