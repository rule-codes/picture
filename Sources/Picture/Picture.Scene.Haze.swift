internal import Attenuation
import Numeric

extension Picture.Scene {
    public struct Haze: Sendable, Hashable {
        public var color: Picture.Color
        public var density: Double

        public init(_ color: Picture.Color, density: Double) {
            self.color = color
            self.density = density
        }
    }
}

extension Picture.Scene.Haze {
    public func share(at distance: Double) -> Double {
        Attenuation.absorbed(density: density, over: distance)
    }

    public func pixel(_ surface: Picture.Pixel, at distance: Double) -> Picture.Pixel {
        let share = share(at: distance)
        guard share > 0 else { return surface }
        return surface.interpolated(to: color.pixel, at: Float(share))
    }
}
