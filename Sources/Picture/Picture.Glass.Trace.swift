public import Refraction
public import Vector

extension Picture.Glass {
    public enum Trace {}
}

extension Picture.Glass.Trace {
    public static let interfaces = 8

    public static let least = 1.0 / 512

    public static let branch = 1.0 / 16

    /// Follows light that meets a glass at a surface, by `Refraction.Trace` of swift-refraction, the GPU's trace too.
    public static func run(
        entering surface: Interface,
        along sight: Vector<3, Double>,
        index: Refraction.Index<Double>,
        next: (_ origin: Vector<3, Double>, _ direction: Vector<3, Double>, _ side: Side) -> Interface?,
        leaving: (Leaf) -> Void
    ) {
        Refraction.Trace<Double>(interfaces: Int32(interfaces), least: least, branch: branch)
            .run(entering: .init(origin: surface.point, direction: sight), normal: surface.normal, index: index) { ray in
                next(ray.origin, ray.direction, ray.inside ? .inside : .outside).map { .init(distance: $0.distance, normal: $0.normal) }
            } leaving: { ray in
                leaving(Leaf(origin: ray.origin, direction: ray.direction, weight: ray.weight, length: ray.length, depth: Int(ray.depth)))
            }
    }

    public static func behind(_ direction: Vector<3, Double>) -> Double {
        let share = Swift.min(Swift.max(-direction[2] / 0.15, 0), 1)
        return share * share * (3 - 2 * share)
    }

}
