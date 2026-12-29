import Numeric
public import Threefry

extension Picture {
    public struct Reveal: Sendable, Hashable {
        public var seeds: [Seed]
        public var key: Threefry.Key
        public var time: Double
        public var harmonics: Cardinal
        public var roughness: Double
        public var drift: Double
        public var points: Cardinal
        public var softness: Double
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
            self.harmonics = harmonics
            self.roughness = roughness
            self.drift = drift
            self.points = points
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
    public func outline(_ index: Ordinal, inset: Double = 0) -> [Picture.Plane.Point<2>] {
        guard let place = Int(exactly: index), place < seeds.count else { return [] }
        return outline(of: seeds[place], at: UInt64(clamping: place), inset: inset)
    }

    func outline(of seed: Seed, at place: UInt64, inset: Double) -> [Picture.Plane.Point<2>] {
        let points = Int(clamping: points)
        let harmonics = Int(clamping: harmonics)
        return (0..<points).map { step in
            let angle = 2 * Double.pi * Double(step) / Double(points)
            var rough = 0.0
            for harmonic in (2...Swift.max(harmonics, 2)) {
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

    public func mask(_ covering: W3C.Compositing.Operator = .destinationIn) -> Picture.Element {
        let shapes: [Picture.Element] = seeds.enumerated().compactMap { index, seed in
            guard seed.size > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(of: seed, at: UInt64(clamping: index), inset: 0)) else { return nil }
            return .fill(shape, .solid(.white))
        }
        return .layer(Picture.Layer(Picture(shapes), effects: edges(softness), operator: covering))
    }

    public func front(_ strengths: [Double], width: Double = 22, softness: Double = 6) -> Picture.Element {
        let fills: [(index: Int, element: Picture.Element)] = seeds.enumerated().compactMap { index, seed in
            guard seed.size > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(of: seed, at: UInt64(clamping: index), inset: 0.03)) else { return nil }
            return (index, .fill(shape, .solid(.white)))
        }
        let rings: [Picture.Element] = zip(seeds, strengths).enumerated().compactMap { index, pair in
            let (seed, strength) = pair
            guard strength > 0, let shape = Picture.Plane.Path.polygon(vertices: outline(of: seed, at: UInt64(clamping: index), inset: 0.012)) else { return nil }
            let stroke = Picture.Element.stroke(shape, .solid(Picture.Color.white.with(alpha: Float(strength))), width: width, join: .round, cap: .round)
            let others = fills.compactMap { $0.index == index ? nil : $0.element }
            let ring: [Picture.Element] = others.isEmpty ? [stroke] : [stroke, .layer(Picture.Layer(Picture(others), operator: .destinationOut))]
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
