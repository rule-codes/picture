import Matrix
import Numeric

extension Painter {
    /// The rays of a trace that wait, kept apart from the stack: eleven words to a ray.
    struct Waiting: Refraction.Waiting {
        var words: Shader.Local<176, UInt32>

        @inline(always)
        init() { words = Shader.Local(6) }
    }
}

extension Painter.Waiting {
    @inline(always)
    subscript(index: Int32) -> Refraction.Trace<Float>.Ray {
        get {
            let at = 11 &* index
            @inline(always)
            func float(_ place: Int32) -> Float { Float(bitPattern: words[at &+ place]) }
            return Refraction.Trace<Float>.Ray(
                origin: Vector([float(0), float(1), float(2)]),
                direction: Vector([float(3), float(4), float(5)]),
                weight: float(6),
                length: float(7),
                depth: Int32(bitPattern: words[at &+ 8]),
                from: Int32(bitPattern: words[at &+ 9]),
                inside: words[at &+ 10] != 0
            )
        }
        set {
            let at = 11 &* index
            @inline(always)
            func put(_ place: Int32, _ value: Float) { words[at &+ place] = value.bitPattern }
            put(0, newValue.origin[0])
            put(1, newValue.origin[1])
            put(2, newValue.origin[2])
            put(3, newValue.direction[0])
            put(4, newValue.direction[1])
            put(5, newValue.direction[2])
            put(6, newValue.weight)
            put(7, newValue.length)
            words[at &+ 8] = UInt32(bitPattern: newValue.depth)
            words[at &+ 9] = UInt32(bitPattern: newValue.from)
            words[at &+ 10] = newValue.inside ? 1 : 0
        }
    }
}
