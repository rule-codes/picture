import Numeric
import Vector

extension Picture.Scene.Material.Shade {
    package struct Prepared: Sendable {
        package let toward: Vector<3, Double>
        package let reach: Double
        package let sheen: Double
        package let power: Double
    }
}

extension Picture.Scene.Material.Shade.Prepared {
    package init(_ shade: Picture.Scene.Material.Shade) {
        let toward = shade.direction
        self.init(
            toward: toward,
            reach: toward.length,
            sheen: shade.sheen,
            power: Swift.max(shade.sharpness, 0)
        )
    }

    package func light(facing normal: Vector<3, Double>) -> Double {
        guard let n = Picture.Scene.Material.Shade.facing(normal) else { return 0 + 0 }
        let cosine = reach > 0 && reach.isFinite ? Swift.max((n.0 * toward[0] + n.1 * toward[1] + n.2 * toward[2]) / reach, 0) : 0
        let edge = 1 - Swift.min(Swift.max(n.2, 0), 1)
        let falloff = edge > 0 ? Double.math.pow(edge, power) : (power == 0 ? 1 : 0)
        return cosine + sheen * falloff
    }
}
