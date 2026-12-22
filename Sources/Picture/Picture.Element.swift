public import Direction
public import Matrix
public import Raster
import Vector

extension Picture {
    @frozen public indirect enum Element: Sendable, Hashable {
        case shape(Shape)

        case sprites(Sprites)

        case scene(Scene)

        case group(Group)

        case layer(Layer)

        case pane(Glass.Pane)
    }
}

extension Picture.Element {
    public static func fill(_ path: Picture.Plane.Path, _ paint: Picture.Paint, rule: Direction::Direction.Winding.Rule = .nonzero) -> Self {
        .shape(Picture.Shape(path, fill: Picture.Shape.Fill(paint, rule: rule)))
    }

    public static func stroke(_ path: Picture.Plane.Path, _ paint: Picture.Paint, pen: Picture.Plane.Path.Stroke) -> Self {
        .shape(Picture.Shape(path, stroke: Picture.Shape.Stroke(paint, pen: pen)))
    }

    public static func stroke(
        _ path: Picture.Plane.Path,
        _ paint: Picture.Paint,
        width: Double,
        join: Picture.Plane.Path.Stroke.Join,
        cap: Picture.Plane.Path.Stroke.Cap
    ) -> Self {
        stroke(path, paint, pen: Picture.Plane.Path.Stroke(width: .quantized(width), join: join, cap: cap))
    }
}

extension Picture.Element {
    public static func falloff(
        _ color: Picture.Color,
        center: Picture.Plane.Point<2>,
        radius: Double,
        core: Double = 0.25
    ) -> Self {
        let (x, y): (Double, Double) = (center[0], center[1])
        let (left, top, right, bottom): (Double, Double, Double, Double) = (x - radius, y - radius, x + radius, y + radius)
        let rectangle = Picture.Plane.Rectangle(llx: .quantized(left), lly: .quantized(top), urx: .quantized(right), ury: .quantized(bottom))
        let square = Picture.Plane.Path(rectangle)
        return .fill(square, .falloff(color, center: center, radius: radius, core: core))
    }
}

extension Picture.Element {
    public static func image(
        _ picture: Picture,
        in rectangle: Picture.Plane.Rectangle,
        scale: Double,
        samples: Cardinal = 1,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent),
        filling area: Picture.Plane.Rectangle? = nil
    ) -> Self {
        let image = Picture.Image(picture, in: rectangle, scale: scale, samples: samples, sampling: sampling, edge: edge)
        return .fill(Picture.area(area ?? rectangle), .image(image))
    }

    public static func image(
        _ picture: Picture,
        in rectangle: Picture.Plane.Rectangle,
        scale: Double,
        samples: Cardinal = 1,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent),
        onto corners: InlineArray<4, Picture.Plane.Point<2>>
    ) throws(Matrix<3, 3, Double>.Error) -> Self {
        let (left, top) = (rectangle.llx.underlying, rectangle.lly.underlying)
        let (right, bottom) = (rectangle.urx.underlying, rectangle.ury.underlying)
        let sources: InlineArray<4, Vector<2, Double>> = [Vector([left, top]), Vector([right, top]), Vector([right, bottom]), Vector([left, bottom])]
        let targets: InlineArray<4, Vector<2, Double>> = [
            Vector([corners[0][0], corners[0][1]]), Vector([corners[1][0], corners[1][1]]),
            Vector([corners[2][0], corners[2][1]]), Vector([corners[3][0], corners[3][1]]),
        ]
        let fit = try Matrix<3, 3, Double>(fitting: sources, onto: targets)
        var image = Picture.Image(picture, in: rectangle, scale: scale, samples: samples, sampling: sampling, edge: edge)
        image.placement = fit.multiplied(by: image.placement)
        guard let quadrilateral = Picture.Plane.Path.polygon(vertices: [corners[0], corners[1], corners[2], corners[3]]) else { return .group(Picture.Group(.empty)) }
        return .fill(quadrilateral, .image(image))
    }
}
