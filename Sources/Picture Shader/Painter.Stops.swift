import Matrix

extension Painter {
    /// A gradient's stops: the parameter of each, one over its gap from the one before, and its pixel.
    package struct Stops {
        let bounds: Shader.Buffer<Float>
        let reciprocals: Shader.Buffer<Float>
        let pixels: Shader.Buffer<SIMD4<Float>>
        let start: Int32
        let count: Int32
    }
}

extension Painter.Stops {
    /// The pixel at a parameter, held to the first stop's before it and the last one's after it.
    @inline(always)
    func pixel(at parameter: Float) -> Shader.Pixel {
        Shader.Pixel(Self.pixel(bounds, reciprocals, pixels, start, count, parameter))
    }

    @inline(never)
    static func pixel(
        _ bounds: Shader.Buffer<Float>,
        _ reciprocals: Shader.Buffer<Float>,
        _ pixels: Shader.Buffer<SIMD4<Float>>,
        _ start: Int32,
        _ count: Int32,
        _ parameter: Float
    ) -> SIMD4<Float> {
        Painter.Ramp.value(
            at: parameter,
            count: count,
            empty: .zero,
            bound: { bounds[start &+ $0] },
            reciprocal: { reciprocals[start &+ $0] },
            value: { pixels[start &+ $0] },
            mixing: { Shader.Pixel($0).interpolated(to: Shader.Pixel($1), at: $2).vector }
        )
    }
}
