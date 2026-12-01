import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `Glass with a body bends light going in and coming out` {}
}

extension `Picture Tests`.`Glass with a body bends light going in and coming out` {
    typealias Tests = `Picture Tests`
    typealias Glass = Picture.Glass
    typealias Body = Picture.Glass.Body

    static func close(_ a: Vector<3, Double>, _ b: Vector<3, Double>, within tolerance: Double = 1e-12) -> Bool {
        Tests.close(a[0], b[0], within: tolerance) && Tests.close(a[1], b[1], within: tolerance) && Tests.close(a[2], b[2], within: tolerance)
    }

    @Test
    func `The glass's index is its medium's by Cauchy's law, never below vacuum's`() {
        let glass = Body(index: 1.5, abbe: 30)
        #expect(glass.index(at: .d) == 1.5)
        #expect(glass.index(at: .init(nanometres: 420)) > glass.index(at: .init(nanometres: 520)))
        #expect(glass.index(at: .init(nanometres: 520)) > glass.index(at: .init(nanometres: 680)))
        let plain = Body()
        #expect(plain.index == 1.5 && plain.medium.abbe == 45)
        let none = Body(abbe: .infinity)
        #expect(none.index(at: .init(nanometres: 420)) == 1.5 && none.index(at: .init(nanometres: 680)) == 1.5)
        #expect(Body(index: 1.01, abbe: 0.01).index(at: .init(nanometres: 700)) == .vacuum)
        #expect(Body(index: 0.8).index == .vacuum)
    }

    @Test
    func `The tint is taken on by the length of the way through`() {
        let split = Tests.pixel(0.9, 0.8, 0.7, 1)
        func pixel(_ glass: Glass, through length: Double) -> Picture.Pixel {
            Glass.Shading(glass).coated(split, through: length)
        }
        let clear = Glass(.body(.init()))
        #expect(pixel(clear, through: 3) == split)
        let tint = Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5)
        let rosy = Glass(.body(.init()), tint: tint)
        #expect(pixel(rosy, through: 0) == split)
        #expect(Tests.close(pixel(rosy, through: 1), tint.pixel.composited(over: split)))
        #expect(Tests.close(pixel(rosy, through: 2), Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.75).pixel.composited(over: split)))
        #expect(pixel(Glass(.body(.init()), tint: .black), through: 0.01) == Tests.pixel(0, 0, 0, 1))
    }

    @Test
    func `A ball enlarges what touches it index over two less index times, and turns it over past its focus`() {
        for index in [1.3, 1.5, 1.7] {
            let touching = Body(index: .init(index)).enlargement(radius: 15, distance: 0)
            #expect(Tests.close(touching, index / (2 - index), within: 1e-12))
        }
        #expect(Tests.close(Body(index: 1.5).enlargement(radius: 2, distance: 0), 3, within: 1e-12))
        let focus = 1.5 * 15 / (2 * 0.5) - 15
        var previous = 0.0
        for distance in stride(from: 0.0, to: focus, by: 0.5) {
            let enlargement = Body(index: 1.5).enlargement(radius: 15, distance: distance)
            #expect(enlargement > previous)
            previous = enlargement
        }
        #expect(Body(index: 1.5).enlargement(radius: 15, distance: focus + 1) < 0)
        #expect(Body(index: 1.5).enlargement(radius: 15, distance: 40) > -1)
        // The law is in units of the picture: a ball twice the size at twice the distance enlarges alike.
        #expect(Tests.close(Body(index: 1.5).enlargement(radius: 30, distance: 6), Body(index: 1.5).enlargement(radius: 15, distance: 3), within: 1e-12))
        #expect(Body(index: 1).enlargement(radius: 15, distance: 3) == 1)
        #expect(Body(index: 1.5).enlargement(radius: 0, distance: 3) == 1)
    }
}
