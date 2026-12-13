import Numeric
public import Vector

extension Picture.Scene.Material {
    public struct Shade: Sendable, Hashable {
        public var ramp: Picture.Gradient

        public var direction: Vector<3, Double>

        public var sheen: Double

        public var sharpness: Double

        public init(ramp: Picture.Gradient, direction: Vector<3, Double>, sheen: Double = 0, sharpness: Double = 2) {
            self.ramp = ramp
            self.direction = direction
            self.sheen = sheen
            self.sharpness = sharpness
        }
    }
}

extension Picture.Scene.Material.Shade {
    public func light(facing normal: Vector<3, Double>) -> Double {
        Prepared(self).light(facing: normal)
    }

    public func cosine(facing normal: Vector<3, Double>) -> Double {
        guard let n = Self.facing(normal) else { return 0 }
        let reach = direction.length
        guard reach > 0, reach.isFinite else { return 0 }
        return Swift.max((n.0 * direction[0] + n.1 * direction[1] + n.2 * direction[2]) / reach, 0)
    }

    public func sheen(facing normal: Vector<3, Double>) -> Double {
        guard let n = Self.facing(normal) else { return 0 }
        let edge = 1 - Swift.min(Swift.max(n.2, 0), 1)
        let power = Swift.max(sharpness, 0)
        let falloff = edge > 0 ? Double.math.pow(edge, power) : (power == 0 ? 1 : 0)
        return sheen * falloff
    }

    public func pixel(facing normal: Vector<3, Double>) -> Picture.Pixel {
        pixel(at: light(facing: normal))
    }

    public func pixel(at light: Double) -> Picture.Pixel {
        ramp.pixel(at: Float(light))
    }

    static func facing(_ normal: Vector<3, Double>) -> (Double, Double, Double)? {
        let length = normal.length
        guard length > 0, length.isFinite else { return nil }
        let sign: Double = normal[2] < 0 ? -1 : 1
        return (sign * normal[0] / length, sign * normal[1] / length, sign * normal[2] / length)
    }
}
