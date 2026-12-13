extension Painter {
    package struct Coverage {
        let values: Shader.Buffer<Float>
        let box: Painter.Box

        @inline(always)
        init(_ values: Shader.Buffer<Float>, _ box: Painter.Box) {
            self.values = values
            self.box = box
        }
    }
}

extension Painter.Coverage {
    @inline(always)
    subscript(x: Int32, y: Int32) -> Float {
        box.contains(x, y) ? values[box.index(x, y)] : 0
    }
}
