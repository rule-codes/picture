#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Picture_Metal
    import Testing

    extension `Metal Tests` {
        typealias Vertex = Point::Point<3, Double>

        static func scene() throws(Projection<Double>.Error) -> Picture.Scene {
            let viewport = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 40, ury: 40)
            let camera = try Picture.Scene.Camera(focal: 40, viewport: viewport, near: 0.1, far: 50, depth: .unit)
            let shade = Picture.Scene.Material.Shade(ramp: Picture.Gradient(evenly: [.black, red, .white]), direction: Vector([0.3, 0.8, 0.5]), sheen: 0.2)
            let turn = Matrix<4, 4, Double>.translation(Vector([0, 0, -5]))
                .multiplied(by: .rotation(aboutY: Angle.Radian.Value(0.5)))
                .multiplied(by: .rotation(aboutX: Angle.Radian.Value(0.7)))
            return Picture.Scene(
                camera: camera,
                viewport: viewport,
                models: [
                    Picture.Scene.Model(Mesh<Vertex>.sphere(radius: 0.6, meridians: 24, parallels: 12), transform: .translation(Vector([-1.2, 0.8, -7])), material: .shaded(shade)),
                    Picture.Scene.Model(
                        Mesh<Vertex>.torus(major: 1.2, minor: 0.5, segments: 48, sides: 24),
                        transform: turn,
                        material: .glass(
                            Picture.Glass(
                                .body(.init(index: 1.5168, abbe: 40)),
                                tint: Picture.Color(red: 1, green: 0.8, blue: 0.9, alpha: 0.2),
                                frost: 1.5,
                                gain: 1.05,
                                saturation: 1.2,
                                adaptation: .init(toward: .black, strength: 0.2)
                            ),
                            distance: 4
                        )
                    ),
                ],
                haze: .init(.white, density: 0.02),
                shadows: [.init(softness: 2, offset: Vector([0, 2]))]
            )
        }

        @Test
        func `The GPU draws a scene of shaded models and traced glass, near the CPU's`() throws {
            let picture = Picture(Self.backdrop + [.scene(try Self.scene())])
            guard let drawn = try Self.drawn(picture) else { return }
            #expect(drawn.fallbacks.isEmpty)
            let far = zip(drawn.cpu.pixels, drawn.metal.pixels).filter { p, q in
                Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha)) > 0.02
            }
            #expect(far.count * 50 <= drawn.cpu.pixels.count, "\(far.count) pixels differ by more than a fiftieth")
            #expect(Self.distance(drawn.cpu, drawn.metal) <= 0.25, "differs by \(Self.distance(drawn.cpu, drawn.metal))")
        }

        @Test
        func `The GPU draws panes of every region, frosted and clear, near the CPU's`() throws {
            let rectangle = Picture.Plane.Rectangle(llx: 6, lly: 7, urx: 33, ury: 31)
            let circle = try Picture.Plane.Circle(center: Self.at(20, 20), radius: .quantized(13))
            let regions: [(String, Picture.Plane.Region)] = [
                ("ball", .ball(circle)),
                ("rectangle", .rectangle(rectangle, radius: 7)),
                ("superellipse", .superellipse(.init(rectangle, radius: 9, exponent: 4))),
                ("path", .path(Self.polygon([Self.at(6, 8), Self.at(33, 10), Self.at(20, 33)]))),
                ("union", .union([.ball(try .init(center: Self.at(13, 20), radius: .quantized(8))), .ball(try .init(center: Self.at(26, 20), radius: .quantized(8)))], radius: 6)),
            ]
            let turned = Picture.Transform(rows: [[0.95, 0.2, -2], [-0.2, 0.95, 4]])
            for (name, region) in regions {
                for frost in [0.0, 2.0] {
                    let glass = Picture.Glass(.body(.init(index: 1.5, abbe: 50)), tint: Picture.Color(red: 1, green: 0.9, blue: 1, alpha: 0.1), frost: frost, saturation: 1.2)
                    let pane = Picture.Glass.Pane(region, glass: glass, thickness: 8, boundary: 7, distance: 3, shadows: [.init(softness: 2, offset: Vector([0, 2]))])
                    guard let drawn = try Self.drawn(Picture(Self.backdrop + [.group(.init([.pane(pane)], transform: turned))])) else { return }
                    #expect(drawn.fallbacks.isEmpty)
                    let far = zip(drawn.cpu.pixels, drawn.metal.pixels).filter { p, q in
                        Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha)) > 0.02
                    }
                    #expect(far.count * 50 <= drawn.cpu.pixels.count, "\(name) \(frost): \(far.count) pixels differ by more than a fiftieth, the most by \(Self.distance(drawn.cpu, drawn.metal))")
                }
            }
        }

        @Test
        func `The GPU draws images in perspective, averaged down and read beyond every edge, within levels of the CPU`() throws {
            let frame = Picture.Plane.Rectangle(llx: 4, lly: 4, urx: 30, ury: 28)
            let edges: [Raster<Picture.Pixel>.Edge] = [.constant(.transparent), .constant(Self.red.pixel), .extend, .wrap, .mirror]
            for edge in edges {
                for samples in [Cardinal.one, 2] {
                    let part = Picture.Image.Part(Self.content, in: frame, scale: 0.5, samples: samples)
                    let leaning = Matrix<3, 3, Double>(rows: [[1.1, 0.2, 3], [0.1, 0.9, 2], [0.008, 0.004, 1]])
                    for placement in [Matrix<3, 3, Double>(part.placement), leaning.multiplied(by: Matrix<3, 3, Double>(part.placement))] {
                        let image = Picture.Image(part, placement: placement, edge: edge)
                        guard let drawn = try Self.drawn(Picture(Self.backdrop + [.fill(Self.triangle, .image(image))])) else { return }
                        #expect(drawn.fallbacks.isEmpty)
                        let agreement = Self.agree(drawn.cpu, drawn.metal)
                        #expect(agreement.beyond * 100 <= drawn.cpu.pixels.count, "\(edge) \(samples): \(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one")
                    }
                }
            }
        }

        @Test
        func `The GPU draws sprites and the effects that read a sheet elsewhere, within levels of the CPU`() throws {
            let turned = Picture.Transform(rows: [[0.9, 0.3, 2], [-0.3, 0.9, 6]])
            func under(_ effect: Picture.Effect) -> Picture {
                Picture(Self.backdrop + [.group(.init([.layer(Picture.Layer(Self.content, effects: [effect]))], transform: turned))])
            }
            let dots: [Picture.Sprites.Sprite] = (0..<40).map { (number: Int) -> Picture.Sprites.Sprite in
                let across = Double(number * 7 % 41)
                let down = Double(number * 11 % 37)
                let radius = 1 + Double(number % 5)
                return Picture.Sprites.Sprite(center: Self.at(across, down), radius: radius, color: Self.blue)
            }
            let sprites = Picture.Sprites(dots)
            let pictures: [(String, Picture)] = [
                ("sprites", Picture(Self.backdrop + [.group(.init([.sprites(sprites)], transform: turned))])),
                ("chromatic", under(.chromatic(.init(red: Vector([1.5, 0.5]), blue: Vector([-1.5, 0]))))),
                ("zoom", under(.zoom(.init(center: Self.at(20, 18), amount: 0.4)))),
                ("swirl", under(.swirl(.init(center: Self.at(20, 18), radius: 18, angle: Angle.Radian.Value(1.5))))),
                ("kaleidoscope", under(.kaleidoscope(.init(center: Self.at(19.3, 18.2), segments: 5, rotation: Angle.Radian.Value(0.3), seam: .init(.white, width: 1), spokes: Self.red)))),
            ]
            for (name, picture) in pictures {
                guard let drawn = try Self.drawn(picture) else { return }
                #expect(drawn.fallbacks.isEmpty, "\(name) fell back: \(drawn.fallbacks)")
                let agreement = Self.agree(drawn.cpu, drawn.metal)
                #expect(agreement.beyond * 100 <= drawn.cpu.pixels.count, "\(name): \(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one")
            }
        }
    }
#endif
