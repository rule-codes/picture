import Numeric
public import Picture

extension Picture {
    /// Pictures that hold a GPU renderer to the renderer in pure Swift, and the measures they are held by: what
    /// the tests of every GPU renderer draw, each on 40 × 40 pixels over `cream`.
    public enum Sample {}
}

extension Picture.Sample {
    public static func at(_ x: Double, _ y: Double) -> Picture.Plane.Point<2> {
        Picture.Plane.Point<2>([x, y])
    }

    public static func polygon(_ corners: [Picture.Plane.Point<2>]) -> Picture.Plane.Path {
        let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
            Picture.Plane.Path.Segment.line(.init(start: start, end: end))
        }
        return Picture.Plane.Path(subpaths: [.init(startPoint: corners[0], segments: sides, isClosed: true)])
    }

    public static func rectangle(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Picture.Plane.Path {
        polygon([at(x, y), at(x + width, y), at(x + width, y + height), at(x, y + height)])
    }

    public static func fill(_ path: Picture.Plane.Path, _ color: Picture.Color, rule: Direction::Direction.Winding.Rule = .nonzero) -> Picture.Element {
        .shape(Picture.Shape(path, fill: .init(.solid(color), rule: rule)))
    }

    public static let triangle = polygon([at(3.2, 2.5), at(37.5, 9.1), at(12.4, 36.8)])
    public static let red = Picture.Color(red: 0.9, green: 0.2, blue: 0.1)
    public static let blue = Picture.Color(red: 0.1, green: 0.3, blue: 0.85, alpha: 0.8)
    public static let cream = Picture.Color(red: 0.96, green: 0.92, blue: 0.82)

    public static let backdrop: [Picture.Element] = [
        fill(rectangle(-10, -10, 60, 60), Picture.Color(red: 0.1, green: 0.15, blue: 0.2)),
        fill(rectangle(18, -10, 4, 60), .white),
        fill(rectangle(-10, 12, 60, 3), Picture.Color(red: 0.9, green: 0.6, blue: 0.1)),
    ]

    public static let content: Picture = [
        fill(triangle, blue),
        fill(rectangle(2, 9, 30, 4), Picture.Color(red: 0.95, green: 0.8, blue: 0.2)),
        fill(rectangle(15, 2, 3, 30), Picture.Color(red: 0.2, green: 0.9, blue: 0.4, alpha: 0.5)),
    ]

    /// The largest difference of any component of any pixel.
    public static func distance(_ a: Raster<Picture.Pixel>, _ b: Raster<Picture.Pixel>) -> Float {
        zip(a.pixels, b.pixels).reduce(0) { largest, pair in
            let (p, q) = pair
            return Swift.max(
                largest,
                abs(p.color.red - q.color.red),
                abs(p.color.green - q.color.green),
                abs(p.color.blue - q.color.blue),
                abs(p.alpha - q.alpha)
            )
        }
    }

    /// Whether the GPU's drawing agrees with the CPU's as a film shows it: encoded to 8-bit levels, no channel more
    /// than two levels apart, and at most one pixel in a thousand more than one level apart. The GPU keeps its
    /// working pixels in half precision, so it is held to this rather than to the CPU's floats.
    public static func agree(_ a: Raster<Picture.Pixel>, _ b: Raster<Picture.Pixel>) -> (agree: Bool, worst: Int, beyond: Int) {
        var worst = 0
        var beyond = 0
        for (p, q) in zip(a.pixels, b.pixels) {
            let e = Pixel::Pixel.BGRA(p)
            let f = Pixel::Pixel.BGRA(q)
            let apart = Swift.max(
                abs(Int(e.red) - Int(f.red)),
                abs(Int(e.green) - Int(f.green)),
                abs(Int(e.blue) - Int(f.blue)),
                abs(Int(e.alpha) - Int(f.alpha))
            )
            worst = Swift.max(worst, apart)
            if apart > 1 { beyond += 1 }
        }
        return (worst <= 2 && beyond * 1000 <= a.pixels.count, worst, beyond)
    }

    /// The pictures the GPU draws whole, by name, each with the largest difference from the CPU it is held to.
    public static var ported: [(name: String, picture: Picture, tolerance: Float)] {
        let linear = Picture.Paint.linear(.init(from: at(2, 4), to: at(36, 30), Picture.Gradient(evenly: [red, .white, blue])))
        let radial = Picture.Paint.radial(.init(center: at(18, 21), radius: 17, Picture.Gradient(evenly: [.white, red, .clear])))
        func under(_ effects: [Picture.Effect], opacity: Float = 1, blend: W3C.Compositing.BlendMode = .normal, operator: W3C.Compositing.Operator = .sourceOver) -> Picture {
            Picture(backdrop + [.layer(Picture.Layer(content, effects: effects, opacity: opacity, blend: blend, operator: `operator`))])
        }
        var pictures: [(name: String, picture: Picture, tolerance: Float)] = [
            ("fill", Picture([fill(triangle, blue), fill(rectangle(10.5, 10.25, 17, 9), red, rule: .evenodd)]), 1e-6),
            (
                "curved fill",
                Picture([
                    fill(Picture.Plane.Path(Picture.Plane.Circle(center: at(19.3, 21.7), radius: .quantized(13.6))), red),
                    fill(Picture.Plane.Path(Picture.Plane.Circle(center: at(22, 17), radius: .quantized(6.25))), blue, rule: .evenodd),
                ]), 1e-6
            ),
            ("linear", Picture([.fill(triangle, linear)]), 1e-4),
            ("radial", Picture([.fill(rectangle(0, 0, 40, 40), radial)]), 1e-4),
            (
                "clip",
                Picture([
                    .group(.init(content, transform: Picture.Transform(rows: [[0.9, 0.3, 4], [-0.3, 0.9, 6]]), clip: .init(rectangle(4, 4, 24, 20))))
                ]),
                1e-6
            ),
            (
                "rectangles under a clip",
                Picture([
                    .group(
                        .init(
                            [.fill(rectangle(3.3, 5.6, 30.2, 27.9), linear), fill(rectangle(8.25, 1.5, 6.4, 37.75), blue), fill(rectangle(-4, 20.5, 50, 0.4), red)],
                            transform: Picture.Transform(rows: [[-1, 0, 40], [0, 1, 0]]),
                            clip: .init(triangle)
                        )
                    )
                ]),
                1e-4
            ),
            ("blur", under([.blur(.init(deviation: 1.5))]), 1e-5),
            ("blur wide", under([.blur(.init(deviation: 6))]), 1e-5),
            ("blur reduced by two", under([.blur(.init(deviation: 10))]), 2e-2),
            ("blur reduced by four", under([.blur(.init(deviation: 20))]), 2e-2),
            (
                "blur reduced across only",
                Picture([.group(.init([.layer(Picture.Layer(content, effects: [.blur(.init(deviation: 3))]))], transform: Picture.Transform(rows: [[4, 0, -40], [0, 1, 0]])))]), 2e-2
            ),
            ("threshold", under([.threshold(.init(level: 0.3, knee: 0.2))]), 1e-5),
            ("displacement", under([.displacement(.init(seed: .init(1, 2), frequency: 0.2, amplitude: 2))]), 1e-3),
            ("glow", Picture([fill(rectangle(14, 14, 12, 12), red)]).glow(deviation: 3), 1e-5),
            ("reveal", Picture(backdrop + [.layer(Picture.Layer([.layer(Picture.Layer(content)), .layer(Picture.Layer([fill(triangle, .white)], operator: .destinationIn))]))]), 1e-6),
        ]
        for blend in [
            W3C.Compositing.BlendMode.normal, .multiply, .screen, .overlay, .darken, .lighten, .colorDodge, .colorBurn,
            .hardLight, .softLight, .difference, .exclusion, .hue, .saturation, .color, .luminosity,
        ] {
            pictures.append(("blend \(blend)", under([], opacity: 0.7, blend: blend), 1e-5))
        }
        for op in [
            W3C.Compositing.Operator.clear, .copy, .destination, .sourceOver, .destinationOver, .sourceIn, .destinationIn,
            .sourceOut, .destinationOut, .sourceAtop, .destinationAtop, .xor, .lighter,
        ] {
            pictures.append(("operator \(op)", under([], opacity: 0.8, operator: op), 1e-6))
        }
        return pictures
    }

    /// Strokes under every join and cap, on a closed triangle and an open zigzag, one turned and scaled.
    public static var strokes: [(name: String, picture: Picture)] {
        let zigzag = Picture.Plane.Path(subpaths: [
            .init(
                startPoint: at(4, 30),
                segments: [
                    .line(.init(start: at(4, 30), end: at(14, 8))),
                    .line(.init(start: at(14, 8), end: at(22, 32))),
                    .line(.init(start: at(22, 32), end: at(36, 12))),
                ],
                isClosed: false
            )
        ])
        var pictures: [(name: String, picture: Picture)] = []
        for join in [Picture.Plane.Path.Stroke.Join.round, .bevel, .miter(limit: 4)] {
            for cap in Picture.Plane.Path.Stroke.Cap.allCases {
                let pen = Picture.Plane.Path.Stroke(width: 2.5, join: join, cap: cap)
                pictures.append(("triangle \(join) \(cap)", Picture([.stroke(triangle, .solid(red), pen: pen)])))
                pictures.append(("zigzag \(join) \(cap)", Picture([.stroke(zigzag, .solid(blue), pen: pen)])))
            }
        }
        let ring = Picture.Plane.Path(Picture.Plane.Circle(center: at(20, 20), radius: .quantized(12)))
        for join in [Picture.Plane.Path.Stroke.Join.round, .bevel, .miter(limit: 4)] {
            pictures.append(("wide ring \(join)", Picture([.stroke(ring, .solid(red), pen: Picture.Plane.Path.Stroke(width: 12, join: join, cap: .butt))])))
        }
        let lens: [Picture.Plane.Point<2>] =
            (0..<24).map { index in
                let angle = -0.9 + 1.8 * Double(index) / 23
                return at(20 + 16 * Double.math.sin(angle), 31 - 16 * Double.math.cos(angle))
            }
            + (0..<24).map { index in
                let angle = -0.9 + 1.8 * Double(index) / 23
                return at(20 - 16 * Double.math.sin(angle), 9 + 16 * Double.math.cos(angle))
            }
        for join in [Picture.Plane.Path.Stroke.Join.round, .bevel, .miter(limit: 4)] {
            pictures.append(("lens \(join)", Picture([.stroke(polygon(lens), .solid(red), pen: Picture.Plane.Path.Stroke(width: 5, join: join, cap: .butt))])))
        }
        pictures.append(("wide zigzag", Picture([.stroke(zigzag, .solid(blue), pen: Picture.Plane.Path.Stroke(width: 7, join: .miter(limit: 4), cap: .square))])))
        let turned = Picture.Transform(rows: [[0.8, 0.5, 6], [-0.4, 1.1, 4]])
        let pen = Picture.Plane.Path.Stroke(width: 1.5, join: .round, cap: .round)
        pictures.append(("turned", Picture([.group(.init([.stroke(zigzag, .solid(red), pen: pen)], transform: turned))])))
        return pictures
    }

    /// A part of the content kept as an image at `scale` pixels to a unit, shown under a transform.
    public static func kept(scale: Double, under transform: Picture.Transform) -> Picture.Element {
        let rectangle = Picture.Plane.Rectangle(llx: .quantized(0), lly: .quantized(0), urx: .quantized(40), ury: .quantized(40))
        return .group(Picture.Group([.image(content, in: rectangle, scale: scale)], transform: transform))
    }

    /// Pictures that show a kept part: as it stands, moved by a fraction of a pixel, made smaller, and as the
    /// only content of layers that multiply it onto and cut it out of what is behind.
    public static var shown: [(name: String, picture: Picture)] {
        let moved = Picture.Transform(rows: [[1, 0, 3.3], [0, 1, -2.6]])
        let smaller = Picture.Transform(rows: [[0.8, 0, 4.2], [0, 0.8, 5.1]])
        func layer(_ blend: W3C.Compositing.BlendMode, _ operator: W3C.Compositing.Operator, opacity: Float = 1) -> Picture.Element {
            guard case .group(let group) = kept(scale: 1.25, under: smaller) else { return kept(scale: 1.25, under: smaller) }
            return .group(Picture.Group([.layer(Picture.Layer(group.content, opacity: opacity, blend: blend, operator: `operator`))], transform: smaller))
        }
        return [
            ("as it stands", Picture(backdrop + [kept(scale: 1, under: .identity)])),
            ("moved", Picture(backdrop + [kept(scale: 1, under: moved)])),
            ("smaller, from a finer sheet", Picture(backdrop + [kept(scale: 1.25, under: smaller)])),
            ("a layer multiplied", Picture(backdrop + [layer(.multiply, .sourceOver)])),
            ("a layer at part opacity", Picture(backdrop + [layer(.normal, .sourceOver, opacity: 0.6)])),
            ("a layer cut out of what is behind", Picture(backdrop + [layer(.normal, .destinationOut)])),
            ("a layer keeping only what is behind inside it", Picture(backdrop + [layer(.normal, .destinationIn)])),
        ]
    }

    /// Pictures of what a watercolour is made of beyond `ported`: grains alone, one after another and after a
    /// blur, on a layer that multiplies, and a layer cut by another through a part of a picture. Each is held to
    /// `agree`, but with `beyond` pixels allowed more than one level apart where that is more than one in a thousand.
    ///
    /// A grain darkens whole cells, and a GPU renderer finds a pixel's cell in single precision. Under a transform
    /// that turns the cells, a pixel whose centre maps onto the edge of a cell may so fall in the cell next to the
    /// one the renderer in pure Swift finds in double precision, and take that cell's share: a few pixels of a
    /// thousand, each wrong by up to the grain's amount.
    public static var grained: [(name: String, picture: Picture, beyond: Int)] {
        func under(_ effects: [Picture.Effect], opacity: Float = 1, blend: W3C.Compositing.BlendMode = .normal) -> Picture {
            Picture(backdrop + [.layer(Picture.Layer(content, effects: effects, opacity: opacity, blend: blend))])
        }
        let fine = Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.25, size: 1.2))
        let coarse = Picture.Effect.grain(.init(seed: .init(5, 6), amount: 0.1, size: 4.5))
        let turned = Picture.Transform(rows: [[0.9, 0.3, 4], [-0.3, 0.9, 6]])
        let rectangle = Picture.Plane.Rectangle(llx: .quantized(-10), lly: .quantized(-10), urx: .quantized(50), ury: .quantized(50))
        let mask = Picture.Element.layer(
            Picture.Layer([.image(Picture([.layer(Picture.Layer([fill(triangle, .white)], effects: [.blur(.init(deviation: 2))]))]), in: rectangle, scale: 1)], operator: .destinationIn)
        )
        let five = (0..<5).map { Picture.Effect.grain(.init(seed: .init(UInt64($0), 9), amount: 0.05, size: 1.3 + Double($0))) }
        return [
            ("five grains", under(five), 1),
            ("grain", under([fine]), 1),
            ("grains one after another", under([fine, coarse]), 1),
            ("grain after a blur, multiplied", under([.blur(.init(deviation: 0.35)), fine], opacity: 0.9, blend: .multiply), 1),
            ("grain under a transform", Picture([.group(.init([.layer(Picture.Layer(content, effects: [coarse]))], transform: turned))]), 8),
            ("a layer cut by a blurred part", Picture(backdrop + [.layer(Picture.Layer(Picture(content.elements + [mask]), blend: .multiply))]), 1),
        ]
    }
}
