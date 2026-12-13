public import Angle
import Numeric
internal import Picture_Shader
public import Raster

extension Picture.Effect {
    public struct Kaleidoscope: Sendable, Hashable {
        public var center: Picture.Plane.Point<2>
        public var segments: Cardinal
        public var rotation: Angle.Radian.Value<Double>
        public var seam: Seam?
        public var spokes: Picture.Color?

        public init(
            center: Picture.Plane.Point<2>,
            segments: Cardinal,
            rotation: Angle.Radian.Value<Double> = .zero,
            seam: Seam? = nil,
            spokes: Picture.Color? = nil
        ) {
            self.center = center
            self.segments = segments
            self.rotation = rotation
            self.seam = seam
            self.spokes = spokes
        }
    }
}

extension Picture.Effect.Kaleidoscope {
    public func source(of point: Picture.Plane.Point<2>) -> Picture.Plane.Point<2> {
        guard let place = place(of: point) else { return point }
        let read = Painter.Effect.folded(radius: place.radius, within: place.within, sector: place.sector, rotation: rotation.underlying)
        return Picture.Plane.Point<2>([center[0] + read.across, center[1] + read.down])
    }

    public func wedge(of point: Picture.Plane.Point<2>) -> Ordinal? {
        guard let place = place(of: point) else { return nil }
        let sector = (place.turned / place.sector).rounded(.down)
        let count = Double(Int(clamping: segments))
        let whole = sector - (sector / count).rounded(.down) * count
        let wedge = 2 * whole + (place.within >= place.sector / 2 ? 1 : 0)
        guard wedge >= 0, wedge.isFinite else { return nil }
        return Ordinal(UInt(wedge))
    }

    public func holds(_ point: Picture.Plane.Point<2>) -> Bool {
        guard let place = place(of: point) else { return true }
        return place.within <= place.sector / 2
    }

    public func distance(of point: Picture.Plane.Point<2>) -> Double {
        guard segments > .zero else { return .infinity }
        guard let place = place(of: point) else {
            let across = point[0] - center[0]
            let down = point[1] - center[1]
            return (across * across + down * down).squareRoot()
        }
        return Painter.Effect.mirror(radius: place.radius, within: place.within, sector: place.sector)
    }

    public func spoke(at point: Picture.Plane.Point<2>, footprint: Double) -> Double {
        guard segments > .zero else { return 0 }
        let odd = place(of: point).map { $0.within >= $0.sector / 2 } ?? false
        return Painter.Effect.spoke(distance: distance(of: point), odd: odd, footprint: footprint)
    }

    public func seam(at point: Picture.Plane.Point<2>, footprint: Double) -> Double {
        guard let seam, seam.width > 0, segments > .zero else { return 0 }
        return Painter.Effect.seam(distance: distance(of: point), width: seam.width, footprint: footprint)
    }

    public func pixel(_ read: Picture.Pixel, at point: Picture.Plane.Point<2>, footprint: Double) -> Picture.Pixel {
        pixel(read, at: point, footprint: footprint, spokes: spokes?.pixel, seam: seam?.color.pixel)
    }

    public func pixel(
        _ read: Picture.Pixel,
        at point: Picture.Plane.Point<2>,
        footprint: Double,
        spokes: Picture.Pixel?,
        seam: Picture.Pixel?
    ) -> Picture.Pixel {
        var pixel = read
        if let spokes {
            let share = spoke(at: point, footprint: footprint)
            if share > 0 { pixel = pixel.interpolated(to: spokes, at: Float(share)) }
        }
        if let seam {
            let share = self.seam(at: point, footprint: footprint)
            if share > 0 { pixel = Picture.Pixel.transparent.interpolated(to: seam, at: Float(share)).composited(over: pixel) }
        }
        return pixel
    }

    func place(of point: Picture.Plane.Point<2>) -> (radius: Double, turned: Double, within: Double, sector: Double)? {
        Painter.Effect.place(point[0] - center[0], point[1] - center[1], segments: Int(clamping: segments), rotation: rotation.underlying)
    }
}
