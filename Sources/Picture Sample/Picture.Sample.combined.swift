public import Picture

extension Picture.Sample {
    public static var combined: [(name: String, picture: Picture)] {
        let rectangle = Picture.Plane.Rectangle(llx: .quantized(0), lly: .quantized(0), urx: .quantized(40), ury: .quantized(40))
        let inner = Picture([fill(triangle, red), .image(content, in: rectangle, scale: 0.5)])
        let start = at(4, 20)
        let turn = at(30, 20)
        let back = Picture.Plane.Path(subpaths: [
            .init(start: start, segments: [.line(.init(start: start, end: turn)), .line(.init(start: turn, end: at(12, 20)))], isClosed: false)
        ])
        let grain = Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.1, size: 1.2))
        let effects: [[Picture.Effect]] = [
            [.blur(.init(deviation: 1.5))], [.displacement(.init(seed: .init(1, 2), frequency: 0.2, amplitude: 2))], [.blur(.init(deviation: 12))],
            [.threshold(.init(level: 0.3, knee: 0.2))], [grain, grain], [.blur(.init(deviation: 0.35)), grain],
        ]
        let layers = effects.map { Picture.Element.layer(Picture.Layer(content, effects: $0, opacity: 0.5)) }
        let narrow = Picture.Transform(rows: [[5, 0, -20], [0, 1, 0]])
        return [
            ("a part drawn finer than it is shown", Picture(backdrop + [.image(content, in: rectangle, scale: 1, samples: 2), .image(inner, in: rectangle, scale: 1, samples: 3)])),
            ("a part within a part", Picture([.image(inner, in: rectangle, scale: 1)])),
            ("a line that turns straight back", Picture([.stroke(back, .solid(blue), pen: .init(width: 6, join: .round, cap: .butt)), fill(triangle, blue)])),
            ("layers one after another", Picture(backdrop + layers + layers)),
            (
                "layers blurred in one direction, one after another",
                Picture([.group(.init(Picture([layer(content), layer(content), layers[3], layers[0]]), transform: narrow))])
            ),
        ]
        func layer(_ content: Picture) -> Picture.Element { .layer(Picture.Layer(content, effects: [.blur(.init(deviation: 0.2))], opacity: 0.5)) }
    }
}
