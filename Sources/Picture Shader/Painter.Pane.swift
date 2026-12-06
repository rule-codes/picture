import Matrix
import Numeric

extension Painter {
    /// A pane's glass: its region and its profile.
    struct Pane {
        let region: Painter.Region
        let profile: Painter.Profile
    }
}

extension Painter.Pane {
    /// Where a ray within a pane meets its top, its edge or its bottom.
    @inline(always)
    func next(least: Float, _ ray: Refraction.Trace<Float>.Ray) -> Refraction.Trace<Float>.Surface? {
        guard ray.inside else { return nil }
        let origin = ray.origin
        let direction = ray.direction
        let thickness = profile.values.x
        let bottom = direction[2] < 0 ? -origin[2] / direction[2] : Float.infinity
        let ceiling = direction[2] > 0 ? (thickness - origin[2]) / direction[2] : Float.infinity
        let start = region.sample(origin[0], -origin[1])
        let inward = -start.distance
        let rate = -(start.x * direction[0] - start.y * direction[1])
        let edge = rate < 0 ? inward / -rate : Float.infinity
        let end = Swift.min(bottom, Swift.min(ceiling, edge))
        guard end.isFinite, end > 0 else { return nil }
        @inline(always)
        func gap(_ t: Float) -> Float { profile.height(inward + rate * t) - (origin[2] + direction[2] * t) }
        var crossed = Numeric.Crossing.first(after: least, through: end, gap) ?? -1
        if crossed < 0, ceiling <= Swift.min(bottom, edge) { crossed = ceiling }
        if crossed < 0, edge < Swift.min(bottom, ceiling) { crossed = edge }
        if crossed >= 0, crossed < bottom {
            let sample = region.sample(origin[0] + direction[0] * crossed, -(origin[1] + direction[1] * crossed))
            return .init(distance: crossed, normal: profile.normal(sample))
        }
        guard bottom.isFinite else { return nil }
        return .init(distance: bottom, normal: Vector([0, 0, -1]))
    }
}
