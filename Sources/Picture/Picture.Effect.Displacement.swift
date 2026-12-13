public import Noise
import Point
public import Threefry

extension Picture.Effect {
    public struct Displacement: Sendable, Hashable {
        public var seed: Threefry.Key
        public var frequency: Double
        public var amplitude: Double
        public var phase: Double

        public init(seed: Threefry.Key, frequency: Double, amplitude: Double, phase: Double = 0) {
            self.seed = seed
            self.frequency = frequency
            self.amplitude = amplitude
            self.phase = phase
        }
    }
}

extension Picture.Effect.Displacement {
    public func offset(at point: Picture.Plane.Point<2>) -> Vector<2, Double> {
        var caches = Caches()
        return offset(at: point, caches: &caches)
    }

    public func offset(at point: Picture.Plane.Point<2>, caches: inout Caches) -> Vector<2, Double> {
        let position = Point::Point<3, Double>(x: point[0] * frequency, y: point[1] * frequency, z: phase)
        let across = Noise<3, Double>(seed: seed)
        let down = Noise<3, Double>(seed: Threefry.Key(seed.first, seed.second &+ 1))
        let x = across.value(at: position, cache: &caches.across)
        return Vector([amplitude * x, amplitude * down.value(at: position, cache: &caches.down)])
    }

    public func source(of point: Picture.Plane.Point<2>) -> Picture.Plane.Point<2> {
        var caches = Caches()
        return source(of: point, caches: &caches)
    }

    public func source(of point: Picture.Plane.Point<2>, caches: inout Caches) -> Picture.Plane.Point<2> {
        let offset = offset(at: point, caches: &caches)
        return Picture.Plane.Point<2>([point[0] + offset[0], point[1] + offset[1]])
    }
}
