import Numeric
public import Threefry

extension Picture {
    /// What a set of seeds has revealed: each seed an ellipse grown to a size of its own, its edge roughened by
    /// harmonics whose phases are drawn from a key and drift with time, the union softened and displaced. Paint
    /// spreading wet in wet, a growing transition or a reveal is a reveal whose seeds grow; how they grow is the
    /// caller's.
    public struct Reveal: Sendable, Hashable {
        public var seeds: [Seed]
        public var key: Threefry.Key
        /// The time the edges have drifted for, in seconds.
        public var time: Double
        /// The highest harmonic of an edge; the second is the lowest.
        public var harmonics: Int
        /// How far the edge strays, as the first harmonic's share of the radius; the h-th strays this over h.
        public var roughness: Double
        /// How fast the harmonics drift, at most, in radians a second.
        public var drift: Double
        /// The points of an edge.
        public var points: Int
        /// The blur of the union's edge.
        public var softness: Double
        /// How far, and how finely, the union's edge is displaced.
        public var displacement: (amplitude: Double, frequency: Double)

        public init(
            _ seeds: [Seed],
            key: Threefry.Key,
            time: Double = 0,
            harmonics: Cardinal = 12,
            roughness: Double = 0.24,
            drift: Double = 0.3,
            points: Cardinal = 96,
            softness: Double = 3.5,
            displacement: (amplitude: Double, frequency: Double) = (13, 0.03)
        ) {
            self.seeds = seeds
            self.key = key
            self.time = time
            self.harmonics = Int(bitPattern: harmonics)
            self.roughness = roughness
            self.drift = drift
            self.points = Int(bitPattern: points)
            self.softness = softness
            self.displacement = displacement
        }
    }
}

extension Picture.Reveal {
    public static func == (a: Self, b: Self) -> Bool {
        a.seeds == b.seeds && a.key == b.key && a.time == b.time && a.harmonics == b.harmonics && a.roughness == b.roughness
            && a.drift == b.drift && a.points == b.points && a.softness == b.softness
            && a.displacement.amplitude == b.displacement.amplitude && a.displacement.frequency == b.displacement.frequency
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(seeds)
        hasher.combine(key)
        hasher.combine(time)
        hasher.combine(harmonics)
        hasher.combine(roughness)
        hasher.combine(drift)
        hasher.combine(points)
        hasher.combine(softness)
        hasher.combine(displacement.amplitude)
        hasher.combine(displacement.frequency)
    }
}

extension Picture.Reveal {
    /// The rough edge of the seed at `index`, its radius taken in by `inset` (as a share of its radii): each
    /// harmonic h from the second to `harmonics` adds `roughness / h` of the radius at a phase drawn from the key
    /// and the seed's place, turning at a speed drawn the same way, up to `drift`.
    public func outline(_ index: Ordinal, inset: Double = 0) -> [Picture.Plane.Point<2>] {
        let index = Int(bitPattern: index)
        let seed = seeds[index]
        let place = UInt64(bitPattern: Int64(index))
        return (0..<points).map { step in
            let angle = 2 * Double.pi * Double(step) / Double(points)
            var rough = 0.0
            (2...Swift.max(harmonics, 2)).forEach { harmonic in
                let h = UInt64(harmonic)
                let drawn = Threefry.Key(key.first &* 31 &+ place &* 977 &+ h, key.second)
                let phase = 2 * Double.pi * Threefry.Draws(key: drawn, item: h).unit(at: 0, as: Double.self)
                let speed = (2 * Threefry.Draws(key: drawn, item: h &+ 50).unit(at: 0, as: Double.self) - 1) * drift
                rough += roughness / Double(harmonic) * Double.sin(Double(harmonic) * angle + phase + speed * time)
            }
            let radial = Swift.max(0, seed.size * (1 + rough) - inset)
            return Picture.Plane.Point<2>([seed.center[0] + seed.rx * radial * Double.cos(angle), seed.center[1] + seed.ry * radial * Double.sin(angle)])
        }
    }

    /// The union of the grown seeds, softened and displaced, as a mask by `covering`: `destinationIn` keeps what
    /// the seeds reveal, `destinationOut` all but it.
    public func mask(_ covering: W3C.Compositing.Operator = .destinationIn) -> Picture.Element {
        let shapes: [Picture.Element] = seeds.indices.compactMap { index in
            guard seeds[index].size > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(Ordinal(UInt(index)))) else { return nil }
            return .fill(shape, .solid(.white))
        }
        return .layer(Picture.Layer(Picture(shapes), effects: edges(softness), operator: covering))
    }

    /// A band along each seed's front, as a `destinationIn` mask: each `width` wide at its seed's strength, cut where
    /// another seed has already revealed, then softened by `softness` and displaced as the mask is.
    public func front(_ strengths: [Double], width: Double = 22, softness: Double = 6) -> Picture.Element {
        let fills: [(Int, Picture.Element)] = seeds.indices.compactMap { index in
            guard seeds[index].size > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(Ordinal(UInt(index)), inset: 0.03)) else { return nil }
            return (index, .fill(shape, .solid(.white)))
        }
        let rings: [Picture.Element] = seeds.indices.compactMap { index in
            let strength = index < strengths.count ? strengths[index] : 0
            guard strength > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(Ordinal(UInt(index)), inset: 0.012)) else { return nil }
            var ring: [Picture.Element] = [
                .stroke(shape, .solid(Picture.Color.white.with(alpha: Float(strength))), width: width, join: .round, cap: .round)
            ]
            let others = fills.filter { $0.0 != index }.map(\.1)
            if !others.isEmpty { ring.append(.layer(Picture.Layer(Picture(others), operator: .destinationOut))) }
            return .layer(Picture.Layer(Picture(ring)))
        }
        return .layer(Picture.Layer(Picture(rings), effects: edges(softness), operator: .destinationIn))
    }

    func edges(_ softness: Double) -> [Picture.Effect] {
        [
            .blur(.init(deviation: softness)),
            .displacement(.init(seed: key, frequency: displacement.frequency, amplitude: displacement.amplitude)),
        ]
    }
}
