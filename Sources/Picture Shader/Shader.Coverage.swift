extension Shader {
    /// The share of each pixel of a box that something covers, nothing beyond the box.
    package struct Coverage {
        let values: Shader.Buffer<Float>
        let box: Shader.Box

        @inline(always)
        init(_ values: Shader.Buffer<Float>, _ box: Shader.Box) {
            self.values = values
            self.box = box
        }
    }
}

extension Shader.Coverage {
    @inline(always)
    subscript(x: Int32, y: Int32) -> Float {
        box.contains(x, y) ? values[box.index(x, y)] : 0
    }
}
