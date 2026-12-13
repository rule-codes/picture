public import Picture

extension Picture.Glass.Pane {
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
