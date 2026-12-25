extension Picture {
    public struct Plate: Sendable, Hashable {
        public var surface: Picture.Surface

        public var corners: Picture.Corners

        public var edge: Edge?

        public var coat: Picture.Gradient?

        public init(surface: Picture.Surface, corners: Picture.Corners, edge: Edge? = nil, coat: Picture.Gradient? = nil) {
            self.surface = surface
            self.corners = corners
            self.edge = edge
            self.coat = coat
        }
    }
}

extension Picture.Plate {
    public func elements(_ rectangle: Picture.Plane.Rectangle) -> [Picture.Element] {
        guard edge != nil || coat != nil else { return surface.elements(rectangle, corners: corners) }
        return elements(rectangle, outline: corners.path(rectangle))
    }

    public func elements(_ rectangle: Picture.Plane.Rectangle, outline: Picture.Plane.Path) -> [Picture.Element] {
        let surface = surface.elements(rectangle, corners: corners)
        guard edge != nil || coat != nil else { return surface }
        let (top, foot) = (rectangle.lly.underlying, rectangle.ury.underlying)
        let fill = coat.map { coat in
            Picture.Shape.Fill(.linear(.init(from: Picture.Plane.Point<2>([0, top]), to: Picture.Plane.Point<2>([0, foot]), coat)))
        }
        let stroke = edge.map { edge in
            Picture.Shape.Stroke(.solid(edge.color), pen: .init(width: .quantized(edge.pen), join: .round, cap: .round))
        }
        return surface + [.shape(Picture.Shape(outline, fill: fill, stroke: stroke))]
    }
}
