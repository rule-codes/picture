import Numeric
public import Refraction
public import Vector

extension Picture.Glass.Pane {
    public struct Passage: Hashable, Sendable {
        public let pane: Picture.Glass.Pane
        public let entry: Picture.Glass.Trace.Interface

        public init(pane: Picture.Glass.Pane, entry: Picture.Glass.Trace.Interface) {
            self.pane = pane
            self.entry = entry
        }
    }
}

extension Picture.Glass.Pane.Passage {
    public static let sight = Vector<3, Double>([0, 0, -1])

    public init(through pane: Picture.Glass.Pane, at point: Picture.Plane.Point<2>, for sample: Picture.Plane.Region.Sample) {
        let inward = -sample.distance
        let height = pane.height(at: inward)
        self.init(
            pane: pane,
            entry: .init(point: Vector([point[0], -point[1], height]), normal: pane.normal(for: sample), distance: 0)
        )
    }

    public func next(from origin: Vector<3, Double>, along direction: Vector<3, Double>, on side: Picture.Glass.Trace.Side) -> Picture.Glass.Trace.Interface? {
        guard side == .inside else { return nil }
        let thickness = pane.thickness
        let bottom = direction[2] < 0 ? -origin[2] / direction[2] : Double.infinity
        let ceiling = direction[2] > 0 ? (thickness - origin[2]) / direction[2] : Double.infinity
        let start = pane.region.sample(at: .init([origin[0], -origin[1]]))
        let inward = -start.distance
        let rate = -(start.gradient[0] * direction[0] - start.gradient[1] * direction[1])
        let edge = rate < 0 ? inward / -rate : Double.infinity
        let end = Swift.min(bottom, ceiling, edge)
        guard end.isFinite, end > 0 else { return nil }
        func gap(_ t: Double) -> Double {
            pane.height(at: inward + rate * t) - (origin[2] + direction[2] * t)
        }
        var crossed = Numeric.Crossing.first(after: 1e-9 * Swift.max(thickness, 1), through: end, gap)
        if crossed == nil, ceiling <= Swift.min(bottom, edge) { crossed = ceiling }
        if crossed == nil, edge < Swift.min(bottom, ceiling) { crossed = edge }
        if let crossed, crossed < bottom {
            let place = along(origin, direction, crossed)
            let sample = pane.region.sample(at: .init([place[0], -place[1]]))
            return .init(point: place, normal: pane.normal(for: sample), distance: crossed)
        }
        guard bottom.isFinite else { return nil }
        return .init(point: along(origin, direction, bottom), normal: Vector([0, 0, -1]), distance: bottom)
    }

    public func offset(of leaf: Picture.Glass.Trace.Leaf) -> Vector<2, Double>? {
        guard leaf.direction[2] < 0 else { return nil }
        let reach = (leaf.origin[2] + Swift.max(pane.distance, 0)) / -leaf.direction[2]
        let end = along(leaf.origin, leaf.direction, Swift.max(reach, 0))
        return Vector([end[0] - entry.point[0], -(end[1] - entry.point[1])])
    }

    public var normal: Vector<3, Double> { entry.normal }

    public var offset: Vector<2, Double> { offset(for: pane.glass.body?.index ?? .vacuum) }

    public var length: Double {
        guard let index = pane.glass.body?.index else { return 0 }
        return strongest(for: index)?.length ?? 0
    }

    public func offset(for index: Refraction.Index<Double>) -> Vector<2, Double> {
        guard pane.glass.body != nil else { return pane.glass.offset(for: entry.normal) }
        return strongest(for: index).flatMap(offset(of:)) ?? .zero
    }

    public func strongest(for index: Refraction.Index<Double>) -> Picture.Glass.Trace.Leaf? {
        var best: Picture.Glass.Trace.Leaf?
        Picture.Glass.Trace.run(entering: entry, along: Self.sight, index: index, next: next) { leaf in
            guard leaf.direction[2] < 0, leaf.weight > (best?.weight ?? 0) else { return }
            best = leaf
        }
        return best
    }

    func along(_ origin: Vector<3, Double>, _ direction: Vector<3, Double>, _ t: Double) -> Vector<3, Double> {
        Vector([origin[0] + direction[0] * t, origin[1] + direction[1] * t, origin[2] + direction[2] * t])
    }
}
