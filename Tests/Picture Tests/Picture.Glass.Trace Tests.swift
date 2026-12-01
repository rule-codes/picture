import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A ray through glass splits by Fresnel's share at every surface` {}
}

extension `Picture Tests`.`A ray through glass splits by Fresnel's share at every surface` {
    typealias Trace = Picture.Glass.Trace

    static let down = Vector<3, Double>([0, 0, -1])

    static func slab(thickness: Double) -> (_ origin: Vector<3, Double>, _ direction: Vector<3, Double>, _ side: Trace.Side) -> Trace.Interface? {
        { origin, direction, side in
            guard side == .inside else { return nil }
            if direction[2] < 0 {
                let t = -origin[2] / direction[2]
                return t > 1e-9 ? .init(point: Vector([origin[0] + direction[0] * t, origin[1] + direction[1] * t, 0]), normal: Vector([0, 0, -1]), distance: t) : nil
            }
            if direction[2] > 0 {
                let t = (thickness - origin[2]) / direction[2]
                return t > 1e-9 ? .init(point: Vector([origin[0] + direction[0] * t, origin[1] + direction[1] * t, thickness]), normal: Vector([0, 0, 1]), distance: t) : nil
            }
            return nil
        }
    }

    static func leaves(
        _ index: Refraction.Index<Double>,
        entering: Trace.Interface,
        along sight: Vector<3, Double>,
        next: (Vector<3, Double>, Vector<3, Double>, Trace.Side) -> Trace.Interface?
    ) -> [Trace.Leaf] {
        var found: [Trace.Leaf] = []
        Trace.run(entering: entering, along: sight, index: index, next: next) { found.append($0) }
        return found
    }

    @Test
    func `Head-on, a slab mirrors Fresnel's share and passes the rest, and a weak bounce inside leaves as it stands`() {
        let r = Refraction.Interface(from: .vacuum, into: 1.5).reflectance(cosine: 1)
        let found = Self.leaves(1.5, entering: .init(point: Vector([0, 0, 2]), normal: Vector([0, 0, 1]), distance: 0), along: Self.down, next: Self.slab(thickness: 2))
        let mirrored = found.filter { $0.direction[2] > 0 }.map(\.weight).reduce(0, +)
        let passed = found.filter { $0.direction[2] < 0 }.map(\.weight).reduce(0, +)
        #expect(abs(passed - (1 - r) * (1 - r)) < 1e-9)
        #expect(abs(mirrored - (r + (1 - r) * r)) < 1e-9)
        #expect(mirrored + passed > 1 - 2 * Trace.least)
        #expect(found.filter { $0.direction[2] < 0 }.allSatisfy { abs($0.length - 2) < 1e-9 })
    }

    @Test
    func `An index of one passes everything straight on`() {
        let found = Self.leaves(1, entering: .init(point: Vector([0, 0, 2]), normal: Vector([0.6, 0, 0.8]), distance: 0), along: Self.down, next: Self.slab(thickness: 2))
        #expect(found.count == 1)
        #expect(found[0].weight == 1)
        #expect(found[0].direction == Self.down)
    }

    @Test
    func `Past the critical angle a face passes nothing and mirrors everything back in`() {
        let sine = 0.9
        let inside = Vector<3, Double>([sine, 0, -(1 - sine * sine).squareRoot()])
        var walls = 0
        let next: (Vector<3, Double>, Vector<3, Double>, Trace.Side) -> Trace.Interface? = { origin, direction, side in
            walls += 1
            return Self.slab(thickness: 2)(origin, direction, side)
        }
        let n: Refraction.Index<Double> = 1.5
        let entry = Trace.Interface(point: Vector([0, 0, 2]), normal: Vector([-inside[0], 0, -inside[2]]).map { $0 }, distance: 0)
        let sight = Refraction.Interface(from: n, into: .vacuum).refracted(inside, at: Vector([-inside[0], 0, -inside[2]])).value
        let found = Self.leaves(n, entering: entry, along: sight, next: next)
        #expect(walls == Trace.interfaces - 1)
        #expect(found.allSatisfy { $0.direction[2] > 0 || $0.depth >= Trace.interfaces })
    }

    @Test
    func `Light that leaves a body and meets it again goes back in`() {
        var calls = 0
        let next: (Vector<3, Double>, Vector<3, Double>, Trace.Side) -> Trace.Interface? = { origin, direction, side in
            calls += 1
            if side == .inside {
                let t = -(origin[2] - 1) / direction[2]
                return t > 1e-9 ? .init(point: Vector([origin[0], origin[1], 1]), normal: Vector([0, 0, -1]), distance: t) : nil
            }
            guard origin[2] > 0.5 else { return nil }
            return .init(point: Vector([origin[0], origin[1], 0]), normal: Vector([0, 0, 1]), distance: 1)
        }
        let found = Self.leaves(1.5, entering: .init(point: Vector([0, 0, 2]), normal: Vector([0, 0, 1]), distance: 0), along: Self.down, next: next)
        let passed = found.filter { $0.direction[2] < 0 }
        #expect(passed.contains { $0.origin[2] < 0.5 })
        #expect(calls > 2)
    }
}
