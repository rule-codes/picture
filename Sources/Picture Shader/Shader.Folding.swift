import Matrix

extension Shader {
    /// A layer's sheet put onto the canvas, with the layer's last mask and grains applied on the way.
    package struct Folding: Shader.Kernel {
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let sheet: Shader.Buffer<SIMD4<Float16>>
        let veil: Shader.Buffer<SIMD4<Float16>>
        let cover: Shader.Buffer<Float>
        let child: Shader.Child

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let masks: Int32 = arguments[9][0]
            canvas = Shader.Canvas(
                Shader.Sheet(arguments[0], Shader.Box(arguments[1][0])),
                clip: Shader.Coverage(arguments[6], Shader.Box(arguments[7][0])),
                masks != 0
            )
            visit = Shader.Box(arguments[2][0])
            sheet = arguments[3]
            veil = arguments[4]
            cover = arguments[5]
            child = Shader.Child(arguments, 8)
        }
    }
}

extension Shader.Folding {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        canvas.put(child.folded(sheet, veil: veil, cover: cover, x, y), x, y, child.mode)
    }
}
