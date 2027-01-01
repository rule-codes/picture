import Byte
import Testing

@testable import Picture_Coder

#if Coder
    @Suite struct `Picture.Coder.Writer Tests` {
        typealias Forms = `Coder Tests`
        typealias Point = Picture.Plane.Point<2>

        static let red = Picture.Color(red: 1, green: 0, blue: 0)
        static let path = Forms.square

        static func other() throws -> Picture.Plane.Path {
            try Forms.curves()
        }

        static func picture(_ color: Picture.Color = .white) -> Picture {
            [.fill(path, .solid(color))]
        }

        static func expect<Part, Whole: Picture.Coder.Coded & Equatable>(
            _ base: Part,
            derived: Set<String> = [],
            in whole: (Part) -> Whole,
            changing changes: [(String, (inout Part) -> Void)],
            sourceLocation: SourceLocation = #_sourceLocation
        ) throws {
            let stored = Set(Mirror(reflecting: base).children.compactMap(\.label)).subtracting(derived)
            #expect(Set(changes.map(\.0)) == stored, "every stored property of \(Part.self)", sourceLocation: sourceLocation)
            let original = whole(base)
            let written = try Whole.coder.serialize(original)
            for (name, change) in changes {
                var part = base
                change(&part)
                let changed = whole(part)
                let bytes = try Whole.coder.serialize(changed)
                var input = bytes[...]
                let read = try Whole.coder.parse(&input)
                #expect(changed != original, "\(Part.self).\(name)", sourceLocation: sourceLocation)
                #expect(bytes != written, "\(Part.self).\(name)", sourceLocation: sourceLocation)
                #expect(read == changed, "\(Part.self).\(name)", sourceLocation: sourceLocation)
            }
        }

        static func differ(_ pictures: [Picture], sourceLocation: SourceLocation = #_sourceLocation) throws {
            var seen: [[Byte]] = []
            for (number, picture) in pictures.enumerated() {
                let bytes = try picture.bytes()
                #expect(!seen.contains(bytes), "picture \(number)", sourceLocation: sourceLocation)
                #expect(try Picture(bytes: bytes) == picture, "picture \(number)", sourceLocation: sourceLocation)
                seen.append(bytes)
            }
        }

        @Test func `every stored property of a picture, its colours and its paints is written`() throws {
            try Self.expect(Picture([]), in: { $0 }, changing: [("elements", { $0.elements = Self.picture().elements })])
            try Self.expect(
                Picture.Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.4),
                in: { $0 },
                changing: [
                    ("red", { $0.red = 0.5 }), ("green", { $0.green = 0.5 }), ("blue", { $0.blue = 0.5 }), ("alpha", { $0.alpha = 0.5 }),
                ]
            )
            let other = try Self.other()
            try Self.expect(
                Picture.Clip(Self.path),
                in: { $0 },
                changing: [("path", { $0.path = other }), ("rule", { $0.rule = .evenodd })]
            )
            try Self.expect(
                Picture.Gradient.Stop(offset: 0, color: .white),
                in: { $0 },
                changing: [("offset", { $0.offset = 0.5 }), ("color", { $0.color = Self.red })]
            )
            try Self.expect(
                Forms.gradient,
                derived: ["ramp"],
                in: { $0 },
                changing: [("stops", { $0 = Picture.Gradient(Array($0.stops.dropLast())) })]
            )
            try Self.expect(
                Picture.Paint.Linear(from: .init([0, 0]), to: .init([1, 1]), Forms.gradient),
                in: { Picture.Paint.linear($0) },
                changing: [
                    ("start", { $0.start = .init([2, 0]) }), ("end", { $0.end = .init([2, 1]) }), ("gradient", { $0.gradient = .init([]) }),
                ]
            )
            try Self.expect(
                Picture.Paint.Radial(center: .init([0, 0]), radius: 1, Forms.gradient),
                in: { Picture.Paint.radial($0) },
                changing: [("center", { $0.center = .init([2, 0]) }), ("radius", { $0.radius = 2 }), ("gradient", { $0.gradient = .init([]) })]
            )
        }

        @Test func `every stored property of shapes, sprites, layers and groups is written`() throws {
            let other = try Self.other()
            let pen = Picture.Plane.Path.Stroke(width: .init(_unchecked: 1), join: .round, cap: .round)
            let fill = Picture.Shape.Fill(.solid(.white))
            let stroke = Picture.Shape.Stroke(.solid(.black), pen: pen)
            try Self.expect(
                Picture.Shape(Self.path, fill: fill, stroke: stroke),
                in: { $0 },
                changing: [("path", { $0.path = other }), ("fill", { $0.fill = nil }), ("stroke", { $0.stroke = nil })]
            )
            try Self.expect(fill, in: { $0 }, changing: [("paint", { $0.paint = .solid(Self.red) }), ("rule", { $0.rule = .evenodd })])
            try Self.expect(
                stroke,
                in: { $0 },
                changing: [
                    ("paint", { $0.paint = .solid(Self.red) }),
                    ("pen", { $0.pen = .init(width: .init(_unchecked: 1), join: .round, cap: .butt) }),
                ]
            )
            let sprite = Picture.Sprites.Sprite(center: .init([1, 1]), radius: 2, color: .white)
            try Self.expect(
                Picture.Sprites([sprite], profile: .hard),
                in: { $0 },
                changing: [("sprites", { $0.sprites.append(sprite) }), ("profile", { $0.profile = .soft })]
            )
            try Self.expect(
                sprite,
                in: { Picture.Sprites([$0], profile: .hard) },
                changing: [("center", { $0.center = .init([2, 1]) }), ("radius", { $0.radius = 3 }), ("color", { $0.color = Self.red })]
            )
            try Self.expect(
                Picture.Layer(Self.picture()),
                in: { $0 },
                changing: [
                    ("content", { $0.content = Self.picture(Self.red) }), ("effects", { $0.effects = [.blur(.init(deviation: 1))] }),
                    ("opacity", { $0.opacity = 0.5 }), ("blend", { $0.blend = .multiply }), ("operator", { $0.operator = .copy }),
                ]
            )
            try Self.expect(
                Picture.Group(Self.picture()),
                in: { $0 },
                changing: [
                    ("content", { $0.content = Self.picture(Self.red) }), ("transform", { $0.transform = .init(rows: [[1, 0, 1], [0, 1, 0]]) }),
                    ("clip", { $0.clip = .init(Self.path) }),
                    ("studio", { $0.studio = .init(backdrop: .init(floor: .zero, horizon: .zero, ceiling: .zero, band: 0.5), lights: []) }),
                ]
            )
        }

        @Test func `every stored property of the effects is written`() throws {
            func effect<Value>(_ make: @escaping (Value) -> Picture.Effect) -> (Value) -> Picture.Layer {
                { Picture.Layer([], effects: [make($0)]) }
            }
            try Self.expect(Picture.Effect.Blur(deviation: 1), in: effect(Picture.Effect.blur), changing: [("deviation", { $0.deviation = 2 })])
            try Self.expect(
                Picture.Effect.Zoom(center: .init([0, 0]), amount: 0.25),
                in: effect(Picture.Effect.zoom),
                changing: [("center", { $0.center = .init([1, 0]) }), ("amount", { $0.amount = 0.5 })]
            )
            try Self.expect(
                Picture.Effect.Chromatic(red: Vector([1, 0]), green: Vector([0, 1]), blue: Vector([1, 1])),
                in: effect(Picture.Effect.chromatic),
                changing: [("red", { $0.red = Vector([2, 0]) }), ("green", { $0.green = Vector([0, 2]) }), ("blue", { $0.blue = Vector([2, 2]) })]
            )
            try Self.expect(
                Picture.Effect.Pixelation(origin: .init([0, 0]), width: 2, height: 3),
                in: effect(Picture.Effect.pixelation),
                changing: [("origin", { $0.origin = .init([1, 0]) }), ("width", { $0.width = 4 }), ("height", { $0.height = 4 })]
            )
            let seam = Picture.Effect.Kaleidoscope.Seam(.black, width: 1)
            let kaleidoscope = Picture.Effect.Kaleidoscope(center: .init([0, 0]), segments: 6, seam: seam, spokes: .white)
            try Self.expect(
                kaleidoscope,
                in: effect(Picture.Effect.kaleidoscope),
                changing: [
                    ("center", { $0.center = .init([1, 0]) }), ("segments", { $0.segments = 5 }), ("rotation", { $0.rotation = .init(_unchecked: 0.5) }),
                    ("seam", { $0.seam = nil }), ("spokes", { $0.spokes = nil }),
                ]
            )
            try Self.expect(
                seam,
                in: effect {
                    var changed = kaleidoscope
                    changed.seam = $0
                    return .kaleidoscope(changed)
                },
                changing: [("color", { $0.color = Self.red }), ("width", { $0.width = 2 })]
            )
            try Self.expect(
                Picture.Effect.Displacement(seed: .init(1, 2), frequency: 0.1, amplitude: 3, phase: 0.5),
                in: effect(Picture.Effect.displacement),
                changing: [
                    ("seed", { $0.seed = .init(1, 3) }), ("frequency", { $0.frequency = 0.2 }), ("amplitude", { $0.amplitude = 4 }),
                    ("phase", { $0.phase = 1 }),
                ]
            )
            try Self.expect(
                Picture.Effect.Swirl(center: .init([0, 0]), radius: 5, angle: .init(_unchecked: 1)),
                in: effect(Picture.Effect.swirl),
                changing: [("center", { $0.center = .init([1, 0]) }), ("radius", { $0.radius = 6 }), ("angle", { $0.angle = .init(_unchecked: 2) })]
            )
            try Self.expect(
                Picture.Effect.Grain(seed: .init(1, 2), amount: 0.2, size: 1.5),
                in: effect(Picture.Effect.grain),
                changing: [("seed", { $0.seed = .init(2, 2) }), ("amount", { $0.amount = 0.3 }), ("size", { $0.size = 2 })]
            )
            try Self.expect(
                Picture.Effect.Threshold(level: 0.5, knee: 0.1),
                in: effect(Picture.Effect.threshold),
                changing: [("level", { $0.level = 0.6 }), ("knee", { $0.knee = 0.2 })]
            )
        }

        @Test func `every stored property of glass, its panes and their shadows is written`() throws {
            let glass = Forms.glass
            let shadow = Picture.Glass.Shadow(color: .black, softness: 1, offset: Vector([0, 1]))
            let region = Picture.Plane.Region.ball(.init(center: .init([1, 2]), radius: 3))
            let pane = Picture.Glass.Pane(region, glass: glass, shadows: [shadow])
            try Self.expect(
                glass,
                in: { Picture.Glass.Pane(region, glass: $0) },
                changing: [
                    ("surface", { $0.surface = .skin(bend: 0.5) }), ("tint", { $0.tint = Self.red }), ("frost", { $0.frost = 4 }),
                    ("gain", { $0.gain = 2 }), ("saturation", { $0.saturation = 0.5 }), ("adaptation", { $0.adaptation = nil }),
                ]
            )
            try Self.expect(
                Picture.Glass.Adaptation(toward: .black, strength: 0.25),
                in: {
                    var changed = glass
                    changed.adaptation = $0
                    return Picture.Glass.Pane(region, glass: changed)
                },
                changing: [("color", { $0.color = Self.red }), ("strength", { $0.strength = 0.5 })]
            )
            try Self.expect(
                pane,
                in: { $0 },
                changing: [
                    ("region", { $0.region = .ball(.init(center: .init([1, 2]), radius: 4)) }), ("glass", { $0.glass = .init() }),
                    ("thickness", { $0.thickness = 1 }), ("boundary", { $0.boundary = 1 }), ("profile", { $0.profile = 1 }),
                    ("distance", { $0.distance = 2 }), ("shadows", { $0.shadows = [] }),
                ]
            )
            try Self.expect(
                shadow,
                in: { Picture.Glass.Pane(region, glass: glass, shadows: [$0]) },
                changing: [("color", { $0.color = Self.red }), ("softness", { $0.softness = 2 }), ("offset", { $0.offset = Vector([1, 1]) })]
            )
        }

        @Test func `every stored property of images and scenes is written`() throws {
            let part = Picture.Image.Part(Self.picture(), in: .init(llx: 0, lly: 0, urx: 8, ury: 8), scale: 1, samples: 2)
            let raster = try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [Picture.Color.white.pixel])
            try Self.expect(
                Picture.Image(raster, placement: Matrix<3, 3, Double>.identity, sampling: .nearest, edge: .mirror),
                in: { Picture.Paint.image($0) },
                changing: [
                    ("stored", { $0.content = .drawing(.init(part)) }),
                    ("placement", { $0.placement = .init(rows: [[1, 0, 1], [0, 1, 0], [0, 0, 1]]) }),
                    ("sampling", { $0.sampling = .bilinear }), ("edge", { $0.edge = .wrap }),
                ]
            )
            var scene = try Forms.scene()
            let shadow = Picture.Glass.Shadow(color: .black, softness: 1, offset: Vector([0, 1]))
            try Self.expect(
                scene,
                in: { $0 },
                changing: [
                    ("camera", { $0.camera.view = .translation(Vector([0, 0, -6])) }), ("viewport", { $0.viewport = .init(llx: 0, lly: 0, urx: 16, ury: 24) }),
                    ("models", { $0.models.removeLast() }), ("haze", { $0.haze = nil }), ("shadows", { $0.shadows = [shadow, shadow] }),
                ]
            )
            let projection = try Projection<Double>(.orthographic, left: -1, right: 1, bottom: -1, top: 1, near: 1, far: 10, depth: .unit)
            try Self.expect(
                scene.camera,
                in: {
                    var changed = scene
                    changed.camera = $0
                    return changed
                },
                changing: [("projection", { $0.projection = projection }), ("view", { $0.view = .identity })]
            )
            try Self.expect(
                try #require(scene.haze),
                in: {
                    var changed = scene
                    changed.haze = $0
                    return changed
                },
                changing: [("color", { $0.color = Self.red }), ("density", { $0.density = 0.5 })]
            )
            let mesh = try Mesh<Point::Point<3, Double>>(
                vertices: [.init(coordinates: Vector([0, 0, 0])), .init(coordinates: Vector([2, 0, 0])), .init(coordinates: Vector([0, 2, 0]))],
                faces: [try Polygon(vertices: [Index(_unchecked: 0), Index(_unchecked: 1), Index(_unchecked: 2)])]
            )
            let model = scene.models[0]
            scene.models = [model]
            try Self.expect(
                model,
                in: {
                    var changed = scene
                    changed.models = [$0]
                    return changed
                },
                changing: [
                    ("mesh", { $0.mesh = mesh }), ("transform", { $0.transform = .translation(Vector([1, 0, 0])) }),
                    ("material", { $0.material = .flat(Self.red) }),
                ]
            )
            let shade = Picture.Scene.Material.Shade(ramp: Forms.gradient, direction: Vector([0, 0, 1]), sheen: 0.3, sharpness: 4)
            try Self.expect(
                shade,
                in: {
                    var changed = scene
                    changed.models[0].material = .shaded($0)
                    return changed
                },
                changing: [
                    ("ramp", { $0.ramp = .init([]) }), ("direction", { $0.direction = Vector([0, 1, 0]) }), ("sheen", { $0.sheen = 0.5 }),
                    ("sharpness", { $0.sharpness = 2 }),
                ]
            )
        }

        @Test func `pictures whose paths, pens, regions, edges or lights differ have different bytes`() throws {
            let line = Picture.Plane.Path.Segment.line(.init(start: .init([0, 0]), end: .init([1, 0])))
            func path(_ segments: [Picture.Plane.Path.Segment], from start: Point = .init([0, 0]), closed: Bool = false) -> Picture {
                [.fill(Picture.Plane.Path(subpaths: [.init(start: start, segments: segments, isClosed: closed)]), .solid(.white))]
            }
            try Self.differ([path([]), path([line]), path([line, line]), path([line], from: .init([0, 1])), path([line], closed: true)])

            func pen(_ width: Double, _ join: Picture.Plane.Path.Stroke.Join, _ cap: Picture.Plane.Path.Stroke.Cap) -> Picture {
                [.stroke(Self.path, .solid(.white), pen: .init(width: .init(_unchecked: width), join: join, cap: cap))]
            }
            try Self.differ([
                pen(1, .round, .round), pen(2, .round, .round), pen(1, .bevel, .round), pen(1, .miter(limit: Scale([4])), .round),
                pen(1, .miter(limit: Scale([5])), .round), pen(1, .round, .butt), pen(1, .round, .square),
            ])

            let box = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 4, ury: 3)
            func pane(_ region: Picture.Plane.Region) -> Picture { [.pane(.init(region, glass: .init()))] }
            try Self.differ([
                pane(.ball(.init(center: .init([1, 1]), radius: 1))), pane(.ball(.init(center: .init([2, 1]), radius: 1))),
                pane(.rectangle(box, radius: 0)), pane(.rectangle(box, radius: 1)),
                pane(.superellipse(.init(box, radius: 1, exponent: 4))), pane(.superellipse(.init(box, radius: 1, exponent: 5))),
                pane(.path(Self.path)), pane(.union([.path(Self.path)], radius: 0)), pane(.union([.path(Self.path)], radius: 1)),
            ])

            let raster = try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [Picture.Color.white.pixel])
            let edges: [Raster<Picture.Pixel>.Edge] = [
                .extend, .wrap, .mirror, .constant(Picture.Color.black.pixel), .constant(Picture.Color.white.pixel),
            ]
            try Self.differ(edges.map { [.fill(Self.path, .image(.init(raster, placement: Matrix<3, 3, Double>.identity, edge: $0)))] })

            func lit(_ lights: [Picture.Studio.Light], band: Double = 0.3) -> Picture {
                let backdrop = Picture.Studio.Backdrop(floor: .zero, horizon: .zero, ceiling: .zero, band: band)
                return [.group(.init([], studio: .init(backdrop: backdrop, lights: lights)))]
            }
            func light(
                radiance: Double = 1,
                width: Double = 1,
                height: Double = 1,
                bars: Picture.Studio.Light.Bars? = nil
            ) -> Picture.Studio.Light {
                .init(radiance: Vector([radiance, 1, 1]), toward: .x, width: width, height: height, bars: bars)
            }
            try Self.differ([
                lit([]), lit([], band: 0.4), lit([light()]), lit([light(), light()]), lit([light(radiance: 2)]), lit([light(width: 2)]),
                lit([light(height: 2)]), lit([light(bars: .init(columns: 2, rows: 1, thickness: 0.1))]),
                lit([light(bars: .init(columns: 3, rows: 1, thickness: 0.1))]), lit([light(bars: .init(columns: 2, rows: 2, thickness: 0.1))]),
                lit([light(bars: .init(columns: 2, rows: 1, thickness: 0.2))]),
            ])
        }
    }
#endif
