public import Angle
public import Matrix
import Numeric
public import Typesetting

extension Typesetting.Text {
    public func shape(_ fill: Picture.Shape.Fill) -> Picture.Shape {
        Picture.Shape(Picture.Plane.Path(path), fill: fill)
    }

    public func placed(
        _ fill: Picture.Shape.Fill,
        at point: Picture.Plane.Point<2>,
        anchor: Direction::Direction.Horizontal.Alignment = .leading,
        level: Typesetting.Level = .baseline
    ) -> Picture.Element {
        .group(Picture.Group([.shape(shape(fill))], transform: move(to: point, anchor: anchor, level: level)))
    }

    public func bounds(
        at point: Picture.Plane.Point<2>,
        anchor: Direction::Direction.Horizontal.Alignment = .leading,
        level: Typesetting.Level = .baseline
    ) -> Picture.Plane.Rectangle? {
        Picture.Plane.Path(path).transformed(by: move(to: point, anchor: anchor, level: level)).boundingBox
    }

    func move(to point: Picture.Plane.Point<2>, anchor: Direction::Direction.Horizontal.Alignment, level: Typesetting.Level) -> Picture.Transform {
        let anchored = self.point(at: anchor, level: level)
        return .translation(x: point[0] - anchored[0], y: point[1] + anchored[1])
    }

    public func centered(
        _ fill: Picture.Shape.Fill,
        at point: Picture.Plane.Point<2>,
        anchor: Direction::Direction.Horizontal.Alignment = .leading,
        top: Typesetting.Level = .cap(1)
    ) -> Picture.Element {
        let anchored = self.point(at: anchor)
        let baseline = lines.reduce(0) { $1.baseline }
        let middle = (-baseline - top.height(in: metrics)) / 2
        let move = Picture.Transform.translation(x: point[0] - anchored[0], y: point[1] - middle)
        return .group(Picture.Group([.shape(shape(fill))], transform: move))
    }

    public func wrapped(
        radius: Double,
        start: Angle.Radian.Value<Double> = .zero,
        anchor: Direction::Direction.Horizontal.Alignment = .leading,
        level: Typesetting.Level = .baseline
    ) -> [Matrix<4, 4, Double>] {
        guard radius > 0, radius.isFinite else { return [] }
        let anchored = point(at: anchor, level: level)
        return glyphs.map { glyph in
            let half = glyph.advance / 2
            let angle = start.underlying + (glyph.origin[0] + half - anchored[0]) / radius
            let (cosine, sine) = (Double.cos(angle), Double.sin(angle))
            let height = glyph.origin[1] - anchored[1]
            return Matrix<4, 4, Double>(rows: [
                [cosine, 0, sine, radius * sine - half * cosine],
                [0, -1, 0, height],
                [-sine, 0, cosine, radius * cosine + half * sine],
                [0, 0, 0, 1],
            ])
        }
    }
}
