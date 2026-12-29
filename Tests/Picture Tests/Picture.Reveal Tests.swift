import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A reveal is a mask that grows from its seeds` {}
}

extension `Picture Tests`.`A reveal is a mask that grows from its seeds` {
    typealias Tests = `Picture Tests`

    static let seeds: [Picture.Reveal.Seed] = [
        .init(Tests.at(0, 0), rx: 10, ry: 10, size: 1), .init(Tests.at(50, 0), rx: 10, ry: 10, size: 0), .init(Tests.at(90, 0), rx: 20, ry: 10, size: 0.5),
    ]

    static let reveal = Picture.Reveal(seeds, key: .init(seed: 5))

    static func layer(_ element: Picture.Element) throws -> Picture.Layer {
        guard case .layer(let layer) = element else { throw Missing() }
        return layer
    }

    struct Missing: Swift.Error {}

    static let edges: [Picture.Effect] = [
        .blur(.init(deviation: 3.5)), .displacement(.init(seed: .init(seed: 5), frequency: 0.03, amplitude: 13)),
    ]

    @Test
    func `Two reveals are equal, and hash alike, when every part of them is`() {
        #expect(Self.reveal == Picture.Reveal(Self.seeds, key: .init(seed: 5)))
        #expect(Self.reveal.hashValue == Picture.Reveal(Self.seeds, key: .init(seed: 5)).hashValue)
        let changes: [(inout Picture.Reveal) -> Void] = [
            { $0.seeds.removeLast() }, { $0.key = .init(seed: 6) }, { $0.time = 1 }, { $0.harmonics = 3 }, { $0.roughness = 0 }, { $0.drift = 0 }, { $0.points = 9 },
            { $0.softness = 1 }, { $0.displacement.amplitude = 1 }, { $0.displacement.frequency = 1 },
        ]
        for (index, change) in changes.enumerated() {
            var other = Self.reveal
            change(&other)
            #expect(other != Self.reveal, "change \(index)")
        }
    }

    @Test
    func `The mask is the outline of every seed that has a size, with soft and displaced edges`() throws {
        let mask = try Self.layer(Self.reveal.mask())
        #expect(mask.effects == Self.edges)
        #expect(mask.operator == .destinationIn)
        #expect(mask.content.elements.count == 2)
        let first = try #require(Picture.Plane.Path.polygon(vertices: Self.reveal.outline(0)))
        #expect(mask.content.elements.first == .fill(first, .solid(.white)))
        #expect(try Self.layer(Self.reveal.mask(.destinationOut)).operator == .destinationOut)
    }

    @Test
    func `The front is a ring around each seed that has strength, less what the other seeds cover`() throws {
        let front = try Self.layer(Self.reveal.front([0.5, 1]))
        #expect(front.effects.first == .blur(.init(deviation: 6)))
        #expect(front.content.elements.count == 2)
        for element in front.content.elements {
            let ring = try Self.layer(element).content.elements
            #expect(ring.count == 2)
            let others = try Self.layer(try #require(ring.last))
            #expect(others.operator == .destinationOut)
        }
        let alone = Picture.Reveal([Self.seeds[0]], key: .init(seed: 5))
        let ring = try Self.layer(try #require(try Self.layer(alone.front([1])).content.elements.first))
        #expect(ring.content.elements.count == 1)
        #expect(try Self.layer(Self.reveal.front([])).content.elements.isEmpty)
    }

    @Test
    func `A seed that is not there has no outline, and no points make none`() {
        #expect(Self.reveal.outline(2).count == 96)
        #expect(Self.reveal.outline(3).isEmpty)
        #expect(Self.reveal.outline(Ordinal(UInt.max)).isEmpty)
        var none = Self.reveal
        none.points = 0
        #expect(none.outline(0).isEmpty)
    }

    @Test
    func `A seed without strength has no ring, and strengths past the seeds are nothing`() throws {
        let rings = try Self.layer(Self.reveal.front([0, 0, 1, 1])).content.elements
        #expect(rings == (try Self.layer(Self.reveal.front([0, 0, 1])).content.elements))
        #expect(rings.count == 1)
    }
}
