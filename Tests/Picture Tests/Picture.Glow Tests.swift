import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A glow can spare what a mask covers` {}
}

extension `Picture Tests`.`A glow can spare what a mask covers` {
    typealias Tests = `Picture Tests`

    @Test
    func `Without a mask a glow is the one layer of light it always was`() {
        let picture: Picture = [Tests.shape(4, .white)]
        #expect(picture.glow(deviation: 3, strength: 0.5, sparing: .empty) == picture.glow(deviation: 3, strength: 0.5))
        #expect(
            picture.glow(deviation: 3, strength: 0.5).elements.last
                == .layer(.init(picture, effects: [.blur(.init(deviation: 3))], opacity: 0.5, operator: .lighter))
        )
    }

    @Test
    func `With a mask the light is the blurred picture less the mask, added with the strength`() {
        let picture: Picture = [Tests.shape(4, .white)]
        let mask: Picture = [Tests.shape(1, .black)]
        let light: Picture = [
            .layer(.init(picture, effects: [.blur(.init(deviation: 2))])),
            .layer(.init(mask, operator: .destinationOut)),
        ]
        #expect(
            picture.glow(deviation: 2, strength: 0.75, sparing: mask).elements
                == picture.elements + [.layer(.init(light, opacity: 0.75, operator: .lighter))]
        )
    }
}

extension `Picture Tests`.`A glow can spare what a mask covers` {
    @Test
    func `A glow of strength 0 is the picture itself`() {
        let picture: Picture = [.fill(Picture.Plane.Path.circle(center: .init([2, 2]), radius: 2), .solid(.white))]
        #expect(picture.glow(deviation: 3, strength: 0) == picture)
        #expect(picture.glow(deviation: 3, strength: 0, sparing: picture) == picture)
        #expect(picture.glow(deviation: 3, strength: 0.5) != picture)
    }
}

extension `Picture Tests`.`A glow can spare what a mask covers` {
    @Test
    func `A glow of its own is applied at its strength, more as it flashes, and spares a mask`() {
        let glow = Picture.Glow(deviation: 3, strength: 0.5, flash: 2)
        let picture: Picture = [Tests.shape(4, .white)]
        let mask: Picture = [Tests.shape(1, .black)]
        #expect(Picture.Glow(deviation: 3, strength: 0.5).flash == 0)
        #expect(glow.strength(flash: 0.25) == 1)
        #expect(glow.strength(flash: 0.25, adding: 0.5) == 1.5)
        #expect(glow.applied(to: picture) == picture.glow(deviation: 3, strength: 0.5))
        #expect(glow.applied(to: picture, strength: 1, sparing: mask) == picture.glow(deviation: 3, strength: 1, sparing: mask))
    }
}
