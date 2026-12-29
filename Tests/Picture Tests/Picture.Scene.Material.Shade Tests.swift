import Numeric
import Picture
import Testing

extension `Picture Tests`.`A scene places points of a model in the picture` {
    static let ramp = Picture.Gradient(evenly: [.black, .white])

    @Test
    func `A shaded surface takes most light where it faces the lamp, and the rim adds where it turns away`() {
        let toward = Vector<3, Double>([0.4, 0.55, 0.73])
        let shade = Picture.Scene.Material.Shade(ramp: Self.ramp, direction: toward)
        let length = (0.4 * 0.4 + 0.55 * 0.55 + 0.73 * 0.73).squareRoot()
        #expect(abs(shade.light(facing: toward) - 1) < 1e-12)
        var normals: [Vector<3, Double>] = []
        for a in stride(from: -1.5, through: 1.5, by: 0.1) {
            for b in stride(from: 0.0, through: 3.1, by: 0.1) {
                normals.append(Vector([Double.cos(a) * Double.sin(b), Double.sin(a), Double.cos(a) * Double.cos(b)]))
            }
        }
        #expect(normals.allSatisfy { shade.light(facing: $0) <= 1 + 1e-12 && shade.light(facing: $0) >= 0 })
        #expect(abs(shade.light(facing: Vector([0, 0, 1])) - 0.73 / length) < 1e-12)
        #expect(shade.light(facing: Vector([0, 0, -1])) == shade.light(facing: Vector([0, 0, 1])))
        #expect(shade.light(facing: Vector([-0.4, -0.55, 0.3])) == 0)
        #expect(shade.light(facing: .zero) == 0)
        let rimmed = Picture.Scene.Material.Shade(ramp: Self.ramp, direction: toward, sheen: 0.5, sharpness: 2)
        let edge = Vector<3, Double>([-1, 0, 0])
        #expect(abs(rimmed.light(facing: edge) - 0.5) < 1e-12)
        #expect(abs(rimmed.light(facing: Vector([0, 0, 1])) - shade.light(facing: Vector([0, 0, 1]))) < 1e-12)
        #expect(rimmed.pixel(facing: toward) == Self.ramp.pixel(at: Float(rimmed.light(facing: toward))))
        #expect(Picture.Scene.Material.Shade(ramp: Self.ramp, direction: .zero).light(facing: Vector([0, 0, 1])) == 0)
    }

    @Test
    func `A shade's cosine and sheen are the two parts of its light, and nothing where there is no normal`() {
        let shade = Picture.Scene.Material.Shade(ramp: Self.ramp, direction: Vector([0, 0, 2]), sheen: 0.5, sharpness: 1)
        let slanted = Vector<3, Double>([0.6, 0, 0.8])
        #expect(abs(shade.cosine(facing: slanted) - 0.8) < 1e-12)
        #expect(abs(shade.sheen(facing: slanted) - 0.1) < 1e-12)
        #expect(abs(shade.light(facing: slanted) - 0.9) < 1e-12)
        #expect(shade.cosine(facing: .zero) == 0 && shade.sheen(facing: .zero) == 0)
        #expect(Picture.Scene.Material.Shade(ramp: Self.ramp, direction: .zero).cosine(facing: slanted) == 0)
        #expect(Picture.Scene.Material.Shade(ramp: Self.ramp, direction: Vector([.infinity, 0, 0])).cosine(facing: slanted) == 0)
    }

    @Test
    func `A sheen without sharpness is the same everywhere, and one with it is nothing face on`() {
        let facing = Vector<3, Double>([0, 0, 1])
        for (sharpness, sheen) in [(0.0, 0.5), (-3, 0.5), (2, 0)] {
            let shade = Picture.Scene.Material.Shade(ramp: Self.ramp, direction: Vector([1, 0, 0]), sheen: 0.5, sharpness: sharpness)
            #expect(shade.sheen(facing: facing) == sheen)
            #expect(shade.light(facing: facing) == sheen)
        }
    }
}
