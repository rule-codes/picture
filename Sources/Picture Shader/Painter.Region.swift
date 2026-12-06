import Geometry
import Numeric
import Vector

extension Painter {
    /// A region of the plane as steps read one after another: 0 a ball, 1 a rounded box, 2 a box with superelliptic
    /// corners, 3 a polygon, 4 two joined smoothly.
    package struct Region {
        let values: Shader.Buffer<SIMD4<Float>>
        let steps: Int32
    }
}

extension Painter.Region {
    @inline(always)
    static func length(_ x: Float, _ y: Float) -> Float { (x * x + y * y).squareRoot() }

    /// Two samples joined with a radius, by `Geometry.Region.Sample.joined(with:radius:)`.
    @inline(always)
    static func joined(_ one: Sample, _ other: Sample, _ radius: Float) -> Sample {
        Sample(one.law.joined(with: other.law, radius: radius))
    }

    @inline(always)
    func sample(_ x: Float, _ y: Float) -> Sample { Sample(Self.sample(values, steps, x, y)) }

    @inline(never)
    static func sample(_ values: Shader.Buffer<SIMD4<Float>>, _ steps: Int32, _ x: Float, _ y: Float) -> SIMD4<Float> {
        // WHY: Three words to a sample, eight samples.
        var stack = Shader.Local<24, Float>(5)
        var depth: Int32 = 0
        @inline(always)
        func held(_ place: Int32) -> Sample { Sample(stack[3 &* place], stack[3 &* place &+ 1], stack[3 &* place &+ 2]) }
        @inline(always)
        func put(_ sample: Sample, _ place: Int32) {
            stack[3 &* place] = sample.distance
            stack[3 &* place &+ 1] = sample.x
            stack[3 &* place &+ 2] = sample.y
        }
        var step: Int32 = 0
        while step < steps {
            let head = values[2 &* step]
            let body = values[2 &* step &+ 1]
            step &+= 1
            let kind = Int32(head.x)
            if kind == 4 {
                if depth >= 2 {
                    put(joined(held(depth &- 2), held(depth &- 1), head.y), depth &- 2)
                    depth &-= 1
                }
                continue
            }
            let found: Sample
            switch kind {
            case 0: found = ball(body, x, y)
            case 3: found = polygon(values, 2 &* steps &+ Int32(head.y), Int32(head.z), x, y)
            default: found = box(kind, head, body, x, y)
            }
            if depth < 8 {
                put(found, depth)
                depth &+= 1
            }
        }
        return depth > 0 ? held(0).vector : SIMD4(.infinity, 0, 0, 0)
    }

    @inline(always)
    static func ball(_ body: SIMD4<Float>, _ x: Float, _ y: Float) -> Sample {
        Sample(.ball(x - body.x, y - body.y, radius: body.z))
    }

    @inline(always)
    static func polygon(_ values: Shader.Buffer<SIMD4<Float>>, _ first: Int32, _ count: Int32, _ x: Float, _ y: Float) -> Sample {
        Sample(
            .polygon(x, y) { visit in
                var at = first
                while at < first &+ count {
                    let side = values[at]
                    visit(side.x, side.y, side.z, side.w)
                    at &+= 1
                }
            }
        )
    }

    /// A box with round or superelliptic corners.
    @inline(always)
    static func box(_ kind: Int32, _ head: SIMD4<Float>, _ body: SIMD4<Float>, _ x: Float, _ y: Float) -> Sample {
        Sample(.box(x - body.x, y - body.y, halfX: body.z, halfY: body.w, radius: head.y, exponent: kind == 2 ? head.z : nil))
    }
}
