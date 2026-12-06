import Matrix
import Numeric

extension Painter {
    /// The light that comes through a glass at a point: what is behind it, the studio around it, and where the rays go.
    struct Seeing {
        let behind: Painter.Behind
        let lights: Painter.Lights
        let model: Painter.Model
        let level: Int32
        let frosting: Float
        /// The pixel's own place, and where the surface there is seen; nil when it is behind the eye.
        let point: Point<2, Float>
        let own: Point<2, Float>?
    }
}

extension Painter.Seeing {
    /// How much of what is behind a ray of a direction shows, from none along the glass to all straight through it.
    @inline(always)
    static func portion(_ direction: Vector<3, Float>) -> Float {
        let t = Swift.min(Swift.max(-direction[2] / 0.15, 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Where a ray that leaves the glass is read.
    @inline(always)
    func read(_ ray: Refraction.Trace<Float>.Ray) -> Point<2, Float>? {
        guard let own, ray.direction[2] < 0 else { return nil }
        let reach = Swift.max((model.centre.w - ray.origin[2]) / ray.direction[2], 0)
        let end = ray.origin + ray.direction.scaled(by: reach)
        guard let there = model.raster(end) else { return nil }
        let at = Point<2, Float>(x: point[0] + there[0] - own[0], y: point[1] + there[1] - own[1])
        return at[0].isFinite && at[1].isFinite ? at : nil
    }

    @inline(always)
    func seen(_ at: Point<2, Float>) -> Painter.Pixel { model.adapted(behind.read(level, at[0], at[1], frosting: frosting)) }

    /// Adds a ray that leaves the glass.
    @inline(always)
    func gather(_ ray: Refraction.Trace<Float>.Ray, into gathered: inout Painter.Gathered) {
        let at = read(ray)
        let portion = at != nil ? Self.portion(ray.direction) : 0
        var pixel = portion < 1 ? lights.mirrored(ray.direction) : .transparent
        let coat = model.body.w > 0 ? ray.length / model.body.w : 1
        if portion > 0, let at {
            let mirror = pixel
            let seen = seen(at)
            pixel = portion < 1 ? pixel.interpolated(to: seen, at: portion) : seen
            if ray.weight * portion > gathered.strongest {
                gathered.strongest = ray.weight * portion
                gathered.place = at
                gathered.seen = true
                gathered.mirror = mirror.vector
                gathered.direction = ray.direction
                gathered.weight = ray.weight
                gathered.portion = portion
                gathered.coat = coat
                gathered.depth = ray.depth
            }
        }
        gathered.sum += SIMD4(repeating: ray.weight) * model.coated(pixel, through: coat).vector
        gathered.total += ray.weight
        gathered.leaves &+= 1
    }

    /// What the strongest ray of a trace adds, read elsewhere.
    @inline(always)
    func contribution(_ own: Painter.Gathered, at place: Point<2, Float>) -> SIMD4<Float> {
        let seen = seen(place)
        let mixed = own.portion < 1 ? Painter.Pixel(own.mirror).interpolated(to: seen, at: own.portion) : seen
        return SIMD4(repeating: own.weight) * model.coated(mixed, through: own.coat).vector
    }

    /// Whether three traces of neighbouring wavelengths took the same way, so that the rest can be read between them.
    @inline(always)
    static func agreeing(_ own: Painter.Gathered, _ brief: Painter.Gathered, _ extent: Painter.Gathered) -> Bool {
        guard own.seen, brief.seen, extent.seen, own.leaves == brief.leaves, own.leaves == extent.leaves, own.depth == brief.depth,
            own.depth == extent.depth
        else { return false }
        let strongest = Swift.max(own.strongest, Swift.max(brief.strongest, extent.strongest))
        guard strongest > 0, !(abs(brief.strongest - own.strongest) > 0.05 * strongest),
            !(abs(extent.strongest - own.strongest) > 0.05 * strongest)
        else { return false }
        @inline(always)
        func cosine(_ other: Painter.Gathered) -> Float {
            own.direction.dot(other.direction) / (own.direction.length * other.direction.length)
        }
        guard cosine(brief) > 0.995, cosine(extent) > 0.995 else { return false }
        let acrossX = extent.place[0] - brief.place[0]
        let acrossY = extent.place[1] - brief.place[1]
        let reach = Painter.length(acrossX, acrossY)
        let offsetX = own.place[0] - brief.place[0]
        let offsetY = own.place[1] - brief.place[1]
        let along = reach > 0 ? (offsetX * acrossX + offsetY * acrossY) / reach : 0
        let aside = reach > 0 ? abs(offsetX * acrossY - offsetY * acrossX) / reach : Painter.length(offsetX, offsetY)
        return along >= -0.5 && along <= reach + 0.5 && aside <= 0.25 * reach + 0.5
    }
}
