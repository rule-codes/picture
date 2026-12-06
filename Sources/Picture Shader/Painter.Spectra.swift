import Matrix
import Numeric

extension Painter {
    /// The spectra a dispersive glass is read by: indices, weights, and for each number of wavelengths where they begin.
    struct Spectra {
        let indices: Shader.Buffer<Float>
        let weights: Shader.Buffer<SIMD4<Float>>
        let counts: Shader.Buffer<SIMD2<Int32>>
    }
}

extension Painter.Spectra {
    /// A body's pixel at a point: traced at its own index, and where its colours part at as many wavelengths as they
    /// part by pixels.
    @inline(always)
    func pixel(
        _ seeing: Painter.Seeing,
        entering: Refraction.Trace<Float>.Ray,
        normal: Vector<3, Float>,
        next: (Refraction.Trace<Float>.Ray) -> Refraction.Trace<Float>.Surface?
    ) -> Painter.Pixel {
        let model = seeing.model
        let index = model.index
        var first = Painter.Gathered()
        var brief = Painter.Gathered()
        var total = SIMD4<Float>.zero
        var start: Int32 = 0
        var wavelengths: Int32 = 1
        var pass: Int32 = 0
        while true {
            let at = pass == 0 ? index.x : pass == 1 ? index.y : pass == 2 ? index.z : indices[model.indices &+ start &+ pass &- 3]
            var here = Painter.Gathered()
            Refraction.Trace<Float>().run(entering: entering, normal: normal, index: .init(at), keeping: Painter.Waiting.self, next: next) { ray in
                seeing.gather(ray, into: &here)
            }
            if pass == 0 {
                first = here
                guard index.w != 0, here.seen, index.x > 1 else { return here.pixel }
                let parting = (index.y - index.z) / (index.x - 1)
                let far = Painter.length(here.place[0] - seeing.point[0], here.place[1] - seeing.point[1])
                guard far * parting >= 0.25 else { return here.pixel }
            } else if pass == 1 {
                brief = here
                guard here.seen else { return first.pixel }
            } else if pass == 2 {
                guard here.seen else { return first.pixel }
                let spread = Painter.length(brief.place[0] - here.place[0], brief.place[1] - here.place[1])
                let count: Int32 =
                    !spread.isFinite
                    ? 32 : !(spread > 0.25) ? 1 : Swift.min(Swift.max(Int32(Swift.min(spread, 64).rounded(.up)) &+ 2, 3), 32)
                guard count > 1 else { return first.pixel }
                let chosen = counts[count]
                start = chosen.x
                wavelengths = chosen.y
                if Painter.Seeing.agreeing(first, brief, here) {
                    total = between(seeing, first, brief, here, start, wavelengths)
                    break
                }
            } else {
                total += weighted(start &+ pass &- 3, here.pixel)
                if pass &- 2 >= wavelengths { break }
            }
            pass &+= 1
        }
        return Painter.Pixel(SIMD4(total.x, total.y, total.z, total.w / Float(wavelengths)))
    }

    @inline(always)
    private func weighted(_ place: Int32, _ pixel: Painter.Pixel) -> SIMD4<Float> {
        let weight = weights[place]
        return SIMD4(weight.x, weight.y, weight.z, 1) * pixel.vector
    }

    /// The wavelengths read between three that took the same way, by Lagrange's polynomials of the index.
    @inline(always)
    private func between(
        _ seeing: Painter.Seeing,
        _ own: Painter.Gathered,
        _ brief: Painter.Gathered,
        _ extent: Painter.Gathered,
        _ start: Int32,
        _ wavelengths: Int32
    ) -> SIMD4<Float> {
        let index = seeing.model.index
        let n0 = index.y
        let n1 = index.x
        let n2 = index.z
        let rest = own.sum - seeing.contribution(own, at: own.place)
        var total = SIMD4<Float>.zero
        var number: Int32 = 0
        while number < wavelengths {
            let n = indices[seeing.model.indices &+ start &+ number]
            let l0 = (n - n1) * (n - n2) / ((n0 - n1) * (n0 - n2))
            let l1 = (n - n0) * (n - n2) / ((n1 - n0) * (n1 - n2))
            let l2 = (n - n0) * (n - n1) / ((n2 - n0) * (n2 - n1))
            let at = Point<2, Float>(
                x: l0 * brief.place[0] + l1 * own.place[0] + l2 * extent.place[0],
                y: l0 * brief.place[1] + l1 * own.place[1] + l2 * extent.place[1]
            )
            let pixel = Painter.held((rest + seeing.contribution(own, at: at)) / SIMD4(repeating: own.total))
            total += weighted(start &+ number, pixel)
            number &+= 1
        }
        return total
    }
}
