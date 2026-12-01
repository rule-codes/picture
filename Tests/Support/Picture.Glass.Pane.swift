public import Picture

extension Picture.Glass.Pane {
    /// Every pane of a picture, in its groups and layers too, in the order they are drawn.
    public static func all(in picture: Picture) -> [Self] {
        picture.elements.flatMap { element -> [Self] in
            switch element {
            case .pane(let pane): [pane]
            case .group(let group): all(in: group.content)
            case .layer(let layer): all(in: layer.content)
            default: []
            }
        }
    }
}
