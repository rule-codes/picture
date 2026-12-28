#if (os(macOS) || os(Linux)) && !DEBUG
    import Angle
    import Benchmark
    import Bottosson_Oklab
    import Cardinal
    import Color
    import Direction
    import Geometry
    import IEC_61966_2_1_Pixel
    import ISO_14496_22
    import Interface
    import Matrix
    import Mesh
    import Noise
    import Numeric
    import Picture
    import Pixel
    import Point
    import Projection
    import Raster
    import Raster_Pixel
    import Refraction
    import Renderer
    import Standard_Library_Extensions
    import Studio
    import Testing
    import Threefry
    import Typesetting
    import Vector
    import W3C_Compositing

    extension Allocations {
        static let bytes: Raster<Pixel::Pixel.BGRA> = {
            do {
                return try Raster<Pixel::Pixel.BGRA>(
                    width: 1,
                    height: 1,
                    repeating: Pixel::Pixel.BGRA(linear: Self.picture1, green: Self.picture1, blue: Self.picture1, alpha: Self.picture1)
                )
            } catch {
                return .empty
            }
        }()
        static let picture1: Swift.Float = 1.5
        static let picture2: Picture.Color = Picture.Color.black
        static let picture3: Swift.Double = 1.5
        static let picture8: Picture = Picture.empty
        static let picture12: Picture.Glow = Picture.Glow(deviation: Self.picture3, strength: Self.picture3)
        static let picture13: Picture.Gradient.Stop = Picture.Gradient.Stop(offset: Self.picture1, color: Self.picture2)
        static let picture14: [Picture.Gradient.Stop] = [Self.picture13]
        static let picture18: [Picture.Color] = [Self.picture2]
        static let picture19: Cardinal = 1

        @Test
        func `Picture.Glow.applied(to:sparing:) allocates 3`() {
            Self.record("Picture.Glow.applied(to:sparing:)", expected: 3) { Benchmark.consume(Self.picture12.applied(to: Self.picture8)) }
        }

        @Test
        func `Picture.Glow.applied(to:strength:sparing:) allocates 3`() {
            Self.record("Picture.Glow.applied(to:strength:sparing:)", expected: 3) { Benchmark.consume(Self.picture12.applied(to: Self.picture8, strength: Self.picture3)) }
        }

        @Test
        func `Picture.Gradient.falloff(_:core:stops:) allocates 4`() {
            Self.record("Picture.Gradient.falloff(_:core:stops:)", expected: 4) { Benchmark.consume(Picture.Gradient.falloff(Self.picture2)) }
        }

        @Test
        func `Picture.Gradient.init(_:) allocates 3`() {
            Self.record("Picture.Gradient.init(_:)", expected: 3) { Benchmark.consume(Picture.Gradient(Self.picture14)) }
        }

        @Test
        func `Picture.Gradient.init(evenly:) allocates 4`() {
            Self.record("Picture.Gradient.init(evenly:)", expected: 4) { Benchmark.consume(Picture.Gradient(evenly: Self.picture18)) }
        }

        @Test
        func `Picture.Renderer.init(render:) allocates 1`() {
            Self.record("Picture.Renderer.init(render:)", expected: 1) { Benchmark.consume(Picture.Renderer(render: { _, _ in })) }
        }

        @Test
        func `Picture.glow(deviation:strength:sparing:) allocates 3`() {
            Self.record("Picture.glow(deviation:strength:sparing:)", expected: 3) { Benchmark.consume(Self.picture8.glow(deviation: Self.picture3)) }
        }

        @Test
        func `Raster.init(_:) allocates 1`() {
            Self.record("Raster.init(_:)", expected: 1) { Benchmark.consume(Raster<Picture.Pixel>(Self.bytes)) }
        }

        static let pictureInput1: Geometry<Swift.Double, Picture.Space>.Point<2> = Geometry<Double, Picture.Space>.Point<2>.zero
        static let pictureInput2: Picture.Plane.Point<2> = Self.pictureInput1
        static let pictureInput3: Swift.Double = 1.5
        static let pictureInput17: Picture.Corners = Picture.Corners.capsule
        static let pictureInput14: Geometry<Swift.Double, Picture.Space>.Orthotope<2> = Geometry<Double, Picture.Space>.Orthotope<2>.unit
        static let pictureInput15: Geometry<Swift.Double, Picture.Space>.Rectangle = Self.pictureInput14
        static let pictureInput16: Picture.Plane.Rectangle = Self.pictureInput15
        static let pictureInput7: Picture.Color = Picture.Color.black
        static let pictureInput4: Geometry<Swift.Double, Picture.Space>.Path = Geometry<Double, Picture.Space>.Path.circle(center: Self.pictureInput2, radius: Self.pictureInput3)
        static let pictureInput5: Picture.Plane.Path = Self.pictureInput4
        static let pictureInput36: Picture.Paint = Picture.Paint.solid(Self.pictureInput7)
        static let pictureInput41: Picture = Picture.empty
        static let pictureInput37: Geometry<Swift.Double, Picture.Space>.Path.Stroke.Join = Geometry<Double, Picture.Space>.Path.Stroke.Join.round
        static let pictureInput38: Picture.Plane.Path.Stroke.Join = Self.pictureInput37
        static let pictureInput39: Geometry<Swift.Double, Picture.Space>.Path.Stroke.Cap = Geometry<Double, Picture.Space>.Path.Stroke.Cap.butt
        static let pictureInput40: Picture.Plane.Path.Stroke.Cap = Self.pictureInput39
        static let pictureInput42: Picture.Framing = Picture.Framing(focus: Self.pictureInput2, center: Self.pictureInput2)
        static let pictureInput28: Cardinal = 1
        static let pictureInput43: Picture.Exposure = Picture.Exposure.samples(Self.pictureInput28)
        static let pictureInput68: Picture.Image.Part = Picture.Image.Part(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3)
        static let pictureInput71: Picture.Renderer = Picture.Renderer.absent
        static let pictureInput76: Picture.Image.Source = Picture.Image.Source(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3)
        static let pictureInput77: Matrix<3, 3, Swift.Double> = Matrix<3, 3, Double>.zero
        static let pictureInput78: Picture.Transform = Picture.Transform(at: Self.pictureInput2)
        static let pictureInput47: Byte = Byte(bitPattern: 1)
        static let pictureInput79: [Byte] = [Self.pictureInput47]
        static let pictureInput80: ISO.`14496`.`22`.HeadTable = ISO.`14496`.`22`.HeadTable()
        static let pictureInput81: Swift.Int16 = 1
        static let pictureInput82: Swift.UInt16 = 1
        static let pictureInput83: ISO.`14496`.`22`.HheaTable = ISO.`14496`.`22`.HheaTable(
            ascender: Self.pictureInput81,
            descender: Self.pictureInput81,
            lineGap: Self.pictureInput81,
            advanceWidthMax: Self.pictureInput82,
            numberOfHMetrics: Self.pictureInput82
        )
        static let pictureInput84: ISO.`14496`.`22`.LongHorMetric = ISO.`14496`.`22`.LongHorMetric(advanceWidth: Self.pictureInput82, leftSideBearing: Self.pictureInput81)
        static let pictureInput85: [ISO.`14496`.`22`.LongHorMetric] = [Self.pictureInput84]
        static let pictureInput86: [Swift.Int16] = [Self.pictureInput81]
        static let pictureInput87: ISO.`14496`.`22`.HmtxTable = ISO.`14496`.`22`.HmtxTable(
            hMetrics: Self.pictureInput85,
            leftSideBearings: Self.pictureInput86,
            numberOfHMetrics: Self.pictureInput82
        )
        static let pictureInput88: ISO.`14496`.`22`.MaxpTable = ISO.`14496`.`22`.MaxpTable(numGlyphs: Self.pictureInput82)
        static let pictureInput89: ISO.`14496`.`22`.PlatformID = ISO.`14496`.`22`.PlatformID.unicode
        static let pictureInput11: Swift.UInt32 = 1
        static let pictureInput90: ISO.`14496`.`22`.EncodingRecord = ISO.`14496`.`22`.EncodingRecord(
            platformID: Self.pictureInput89,
            encodingID: Self.pictureInput82,
            subtableOffset: Self.pictureInput11
        )
        static let pictureInput91: [ISO.`14496`.`22`.EncodingRecord] = [Self.pictureInput90]
        static let pictureInput92: [Swift.UInt32: Swift.UInt16] = [Self.pictureInput11: Self.pictureInput82]
        static let pictureInput93: ISO.`14496`.`22`.CmapTable = ISO.`14496`.`22`.CmapTable(
            version: Self.pictureInput82,
            encodingRecords: Self.pictureInput91,
            unicodeMapping: Self.pictureInput92
        )
        static let pictureInput94: ISO.`14496`.`22`.NameID = ISO.`14496`.`22`.NameID.copyright
        static let pictureInput95: ISO.`14496`.`22`.NameRecord = ISO.`14496`.`22`.NameRecord(
            platformID: Self.pictureInput89,
            encodingID: Self.pictureInput82,
            languageID: Self.pictureInput82,
            nameID: Self.pictureInput94,
            length: Self.pictureInput82,
            stringOffset: Self.pictureInput82
        )
        static let pictureInput96: [ISO.`14496`.`22`.NameRecord] = [Self.pictureInput95]
        static let pictureInput12: Swift.String = "a"
        static let pictureInput97: [ISO.`14496`.`22`.NameID: Swift.String] = [Self.pictureInput94: Self.pictureInput12]
        static let pictureInput98: ISO.`14496`.`22`.NameTable = ISO.`14496`.`22`.NameTable(
            format: Self.pictureInput82,
            nameRecords: Self.pictureInput96,
            strings: Self.pictureInput97
        )
        static let pictureInput99: ISO.`14496`.`22`.Fixed = ISO.`14496`.`22`.Fixed(integer: Self.pictureInput81, fraction: Self.pictureInput82)
        static let pictureInput100: Swift.Bool = true
        static let pictureInput101: ISO.`14496`.`22`.PostTable = ISO.`14496`.`22`.PostTable(
            version: Self.pictureInput99,
            italicAngle: Self.pictureInput3,
            underlinePosition: Self.pictureInput81,
            underlineThickness: Self.pictureInput81,
            isFixedPitch: Self.pictureInput100
        )
        static let pictureInput102: ISO.`14496`.`22`.FontFile = ISO.`14496`.`22`.FontFile(
            data: Self.pictureInput79,
            head: Self.pictureInput80,
            hhea: Self.pictureInput83,
            hmtx: Self.pictureInput87,
            maxp: Self.pictureInput88,
            cmap: Self.pictureInput93,
            name: Self.pictureInput98,
            post: Self.pictureInput101
        )
        static let pictureInput103: Picture.Ink = Picture.Ink(font: Self.pictureInput102, size: Self.pictureInput3, color: Self.pictureInput7)
        static let pictureInput107: Picture.Surface = Picture.Surface.fill(Self.pictureInput7)
        static let pictureInput108: Picture.Plate = Picture.Plate(surface: Self.pictureInput107, corners: Self.pictureInput17)
        static let pictureInput111: Picture.Reveal.Seed = Picture.Reveal.Seed(Self.pictureInput2, rx: Self.pictureInput3, ry: Self.pictureInput3, size: Self.pictureInput3)
        static let pictureInput112: [Picture.Reveal.Seed] = [Self.pictureInput111]
        static let pictureInput21: Swift.UInt64 = 1
        static let pictureInput22: Threefry.Key = Threefry.Key(Self.pictureInput21, Self.pictureInput21)
        static let pictureInput113: Picture.Reveal = Picture.Reveal(Self.pictureInput112, key: Self.pictureInput22)
        static let pictureInput115: [Swift.Double] = [Self.pictureInput3]
        static let pictureInput139: Picture.Smear = Picture.Smear()
        static let pictureInput8: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        static let pictureInput9: Picture.Pixel = Self.pictureInput8
        static let pictureInput72: Raster<Picture.Pixel> = Raster<Picture.Pixel>(width: Self.pictureInput28, height: Self.pictureInput28) { _, _ in Self.pictureInput9 } ?? .empty
        static let pictureInput73: Picture.Image = Picture.Image(Self.pictureInput72)
        static let pictureInput144: Picture.Effect.Blur = Picture.Effect.Blur(deviation: Self.pictureInput3)
        static let pictureInput145: Picture.Effect = Picture.Effect.blur(Self.pictureInput144)
        static let pictureInput146: [Picture.Effect] = [Self.pictureInput145]
        static let pictureInput147: Picture.Clip = Picture.Clip(Self.pictureInput5)

        @Test
        func `Geometry.Path.circle(center:radius:) allocates 2`() {
            // CEILING: The returned path owns its subpaths and their segments: two allocations.
            Self.record("Geometry.Path.circle(center:radius:)", expected: 2) { Benchmark.consume(Geometry<Double, Picture.Space>.Path.circle(center: Self.pictureInput2, radius: Self.pictureInput3)) }
        }

        @Test
        func `Picture.Corners.path(_:) allocates 2`() {
            // CEILING: The returned path owns its subpaths and their segments: two allocations.
            Self.record("Picture.Corners.path(_:)", expected: 2) { Benchmark.consume(Self.pictureInput17.path(Self.pictureInput16)) }
        }

        @Test
        func `Picture.Element.falloff(_:center:radius:core:) allocates 7`() {
            // CEILING: The gradient's stops and the three arrays of its ramp, the square's path (two) and the element's box.
            Self.record("Picture.Element.falloff(_:center:radius:core:)", expected: 7) {
                Benchmark.consume(Picture.Element.falloff(Self.pictureInput7, center: Self.pictureInput2, radius: Self.pictureInput3))
            }
        }

        @Test
        func `Picture.Element.fill(_:_:rule:) allocates 1`() {
            // CEILING: The returned element is an indirect case, one box.
            Self.record("Picture.Element.fill(_:_:rule:)", expected: 1) { Benchmark.consume(Picture.Element.fill(Self.pictureInput5, Self.pictureInput36)) }
        }

        @Test
        func `Picture.Element.image(_:in:scale:samples:sampling:edge:filling:) allocates 5`() {
            // CEILING: The boxed drawing and its list of pictures, the area's path (two) and the element's box.
            Self.record("Picture.Element.image(_:in:scale:samples:sampling:edge:filling:)", expected: 5) {
                Benchmark.consume(Picture.Element.image(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3))
            }
        }

        @Test
        func `Picture.Element.stroke(_:_:width:join:cap:) allocates 1`() {
            // CEILING: The returned element is an indirect case, one box.
            Self.record("Picture.Element.stroke(_:_:width:join:cap:)", expected: 1) {
                Benchmark.consume(Picture.Element.stroke(Self.pictureInput5, Self.pictureInput36, width: Self.pictureInput3, join: Self.pictureInput38, cap: Self.pictureInput40))
            }
        }

        @Test
        func `Picture.Framing.callAsFunction(_:) allocates 1`() {
            // CEILING: The returned element is an indirect case, one box.
            Self.record("Picture.Framing.callAsFunction(_:)", expected: 1) { Benchmark.consume(Self.pictureInput42.callAsFunction(Self.pictureInput41)) }
        }

        @Test
        func `Picture.Framing.exposure(_:since:shutter:_:) allocates 2`() {
            // CEILING: The returned picture's array and its element's box.
            Self.record("Picture.Framing.exposure(_:since:shutter:_:)", expected: 2) {
                Benchmark.consume(Self.pictureInput42.exposure(Self.pictureInput41, since: Self.pictureInput42, Self.pictureInput43))
            }
        }

        @Test
        func `Picture.Image.Part.raster(through:) allocates 3`() {
            // CEILING: The raster's pixels, and the group the renderer is given: its array and its box.
            Self.record("Picture.Image.Part.raster(through:)", expected: 3) { do { Benchmark.consume(try Self.pictureInput68.raster(through: Self.pictureInput71)) } catch {} }
        }

        @Test
        func `Picture.Image.Source.drawing(at:) allocates 2`() {
            // CEILING: The smaller source holds its drawing boxed, and the list of the pictures in it.
            Self.record("Picture.Image.Source.drawing(at:)", expected: 2) { Benchmark.consume(Self.pictureInput76.drawing(at: Self.pictureInput3)) }
        }

        @Test
        func `Picture.Image.Source.init(_:) allocates 2`() {
            // CEILING: The image holds its drawing boxed, and the list of the pictures in it: two allocations.
            Self.record("Picture.Image.Source.init(_:)", expected: 2) { Benchmark.consume((Picture.Image.Source(Self.pictureInput68) as Picture.Image.Source)) }
        }

        @Test
        func `Picture.Image.Source.init(_:in:scale:samples:) allocates 2`() {
            // CEILING: The image holds its drawing boxed, and the list of the pictures in it: two allocations.
            Self.record("Picture.Image.Source.init(_:in:scale:samples:)", expected: 2) {
                Benchmark.consume(Picture.Image.Source(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3))
            }
        }

        @Test
        func `Picture.Image.Source.raster(through:) allocates 3`() {
            // CEILING: The raster's pixels, and the group the renderer is given: its array and its box.
            Self.record("Picture.Image.Source.raster(through:)", expected: 3) { do { Benchmark.consume(try Self.pictureInput76.raster(through: Self.pictureInput71)) } catch {} }
        }

        @Test
        func `Picture.Image.init(_: some Drawing, placement: Matrix<3, 3, Double>, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge) allocates 2`() {
            // CEILING: The image holds its drawing boxed, and the list of the pictures in it: two allocations.
            Self.record("Picture.Image.init(_: some Drawing, placement: Matrix<3, 3, Double>, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)", expected: 2) {
                Benchmark.consume(Picture.Image(Self.pictureInput68, placement: Self.pictureInput77))
            }
        }

        @Test
        func `Picture.Image.init(_: some Drawing, placement: Picture.Transform, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge) allocates 2`() {
            // CEILING: The image holds its drawing boxed, and the list of the pictures in it: two allocations.
            Self.record("Picture.Image.init(_: some Drawing, placement: Picture.Transform, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)", expected: 2) {
                Benchmark.consume(Picture.Image(Self.pictureInput68, placement: Self.pictureInput78))
            }
        }

        @Test
        func `Picture.Image.init(_:in:scale:samples:sampling:edge:) allocates 2`() {
            // CEILING: The image holds its drawing boxed, and the list of the pictures in it: two allocations.
            Self.record("Picture.Image.init(_:in:scale:samples:sampling:edge:)", expected: 2) {
                Benchmark.consume(Picture.Image(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3))
            }
        }

        @Test
        func `Picture.Image.init(_:in:scale:samples:sampling:edge:through:) allocates 3`() {
            // CEILING: The raster's pixels, and the group the renderer is given: its array and its box.
            Self.record("Picture.Image.init(_:in:scale:samples:sampling:edge:through:)", expected: 3) {
                do { Benchmark.consume(try Picture.Image(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3, through: Self.pictureInput71)) } catch {}
            }
        }

        @Test
        func `Picture.Ink.text(_:size:figures:) allocates 4`() {
            // CEILING: The typesetting package's text initializer makes them; this method only passes its arguments on.
            Self.record("Picture.Ink.text(_:size:figures:)", expected: 4) { do { Benchmark.consume(try Self.pictureInput103.text(Self.pictureInput12)) } catch {} }
        }

        @Test
        func `Picture.Paint.falloff(_:center:radius:core:) allocates 4`() {
            // CEILING: The returned gradient owns its stops and the three arrays of its ramp.
            Self.record("Picture.Paint.falloff(_:center:radius:core:)", expected: 4) {
                Benchmark.consume(Picture.Paint.falloff(Self.pictureInput7, center: Self.pictureInput2, radius: Self.pictureInput3))
            }
        }

        @Test
        func `Picture.Plate.elements(_:) allocates 4`() {
            // CEILING: The returned array, its element's box and the box's path (two).
            Self.record("Picture.Plate.elements(_:)", expected: 4) { Benchmark.consume(Self.pictureInput108.elements(Self.pictureInput16)) }
        }

        @Test
        func `Picture.Plate.elements(_:outline:) allocates 4`() {
            // CEILING: The returned array, its element's box and the box's path (two).
            Self.record("Picture.Plate.elements(_:outline:)", expected: 4) { Benchmark.consume(Self.pictureInput108.elements(Self.pictureInput16, outline: Self.pictureInput5)) }
        }

        @Test
        func `Picture.Reveal.front(_:width:softness:) allocates 14`() {
            // CEILING: For one seed: its fill and its ring, each from an array of points, the arrays and boxes of the layers around them.
            Self.record("Picture.Reveal.front(_:width:softness:)", expected: 14) { Benchmark.consume(Self.pictureInput113.front(Self.pictureInput115)) }
        }

        @Test
        func `Picture.Reveal.mask(_:) allocates 7`() {
            // CEILING: The outline's points, its path (two), the fill's box, the shapes, the effects and the layer's box.
            Self.record("Picture.Reveal.mask(_:)", expected: 7) { Benchmark.consume(Self.pictureInput113.mask()) }
        }

        @Test
        func `Picture.Smear.callAsFunction(_:in:) allocates 6`() {
            // CEILING: The box's corners, the moved outline, its path (two), the fill's box and the returned array.
            Self.record("Picture.Smear.callAsFunction(_:in:)", expected: 6) { Benchmark.consume(Self.pictureInput139.callAsFunction(Self.pictureInput73, in: Self.pictureInput16)) }
        }

        @Test
        func `Picture.Surface.elements(_:corners:) allocates 4`() {
            // CEILING: The returned array, its element's box and the box's path (two).
            Self.record("Picture.Surface.elements(_:corners:)", expected: 4) { Benchmark.consume(Self.pictureInput107.elements(Self.pictureInput16, corners: Self.pictureInput17)) }
        }

        @Test
        func `Picture.backdrop(_:clip:) allocates 4`() {
            // CEILING: The returned array, the group's box and content, and the layer's box.
            Self.record("Picture.backdrop(_:clip:)", expected: 4) { Benchmark.consume(Self.pictureInput41.backdrop(Self.pictureInput146, clip: Self.pictureInput147)) }
        }

        @Test
        func `Picture.bloom(in:threshold:deviation:octaves:strength:scale:resolution:) allocates 21`() {
            // CEILING: The returned picture holds itself kept and its light: per octave a box and its effects, and two drawings.
            Self.record("Picture.bloom(in:threshold:deviation:octaves:strength:scale:resolution:)", expected: 21) { Benchmark.consume(Self.pictureInput41.bloom(in: Self.pictureInput16)) }
        }

        @Test
        func `Picture.rays(from:in:threshold:length:streaks:strength:scale:resolution:) allocates 23`() {
            // CEILING: The returned picture holds itself kept and its light: per streak a box and its effects, and two drawings.
            Self.record("Picture.rays(from:in:threshold:length:streaks:strength:scale:resolution:)", expected: 23) {
                Benchmark.consume(Self.pictureInput41.rays(from: Self.pictureInput2, in: Self.pictureInput16))
            }
        }

        @Test
        func `Raster.init(width:height:over:) allocates its pixels`() {
            Self.record("Raster.init(width:height:over:)", expected: 1) {
                do throws(Picture.Renderer.Error) {
                    Benchmark.consume(try Raster<Picture.Pixel>(width: 1, height: 1, over: .transparent))
                } catch {}
            }
        }

        static let handPoint: Picture.Plane.Point<2> = Picture.Plane.Point<2>([4, 4])
        static let handRectangle: Picture.Plane.Rectangle = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 8)
        static let handSpace: Point::Point<3, Swift.Double> = Point::Point<3, Double>([0.25, 0.25, -2])
        static let handVector: Vector<3, Swift.Double> = Vector<3, Double>([0, 0, 1])
        static let handModel: Matrix<4, 4, Swift.Double> = Matrix<4, 4, Double>.identity
        static let handProjection: Projection<Swift.Double>? = {
            do {
                return try Projection<Double>(.perspective, left: -1, right: 1, bottom: -1, top: 1, near: 1, far: 100, depth: .unit)
            } catch {
                return nil
            }
        }()
        static let handCamera: Picture.Scene.Camera? = Self.handProjection.map { Picture.Scene.Camera(projection: $0) }
        static let handScene: Picture.Scene? = Self.handCamera.map { Picture.Scene(camera: $0, viewport: Self.handRectangle, models: []) }
        static let handFieldOfView: Angle.Radian.Value<Swift.Double> = Angle.Radian.Value<Double>(1)
        static let handPen: Picture.Plane.Path.Stroke = Picture.Plane.Path.Stroke(width: .quantized(2), join: .round, cap: .round)
        static let handStroke: Picture.Shape.Stroke = Picture.Shape.Stroke(.solid(.white), pen: Self.handPen)
        static let handRegion: Picture.Plane.Region = Picture.Plane.Region.rectangle(Self.handRectangle, radius: 2)
        static let handPane: Picture.Glass.Pane = Picture.Glass.Pane(Self.handRegion, glass: Picture.Glass(.body(Picture.Glass.Body())), thickness: 2, boundary: 2)
        static let handSample: Picture.Plane.Region.Sample = Self.handRegion.sample(at: Self.handPoint)
        static let handPassage: Picture.Glass.Pane.Passage = Picture.Glass.Pane.Passage(through: Self.handPane, at: Self.handPoint, for: Self.handSample)
        static let handLeaf: Picture.Glass.Trace.Leaf? = Self.handPassage.strongest(for: 1.5)
        static let handPicture: Picture = Picture([.fill(Picture.Plane.Path(Self.handRectangle), .solid(.white))])
        static let handPart: Picture.Image.Part = Picture.Image.Part(Self.handPicture, in: Self.handRectangle, scale: 2)
        static let handCorners: InlineArray<4, Picture.Plane.Point<2>> = [
            Picture.Plane.Point<2>([0, 0]), Picture.Plane.Point<2>([8, 0]), Picture.Plane.Point<2>([8, 8]), Picture.Plane.Point<2>([0, 8]),
        ]
        static let handAnchors: InlineArray<6, Vector<2, Swift.Double>> = [Vector([0, 0]), Vector([8, 0]), Vector([0, 8]), Vector([8, 8]), Vector([4, 0]), Vector([0, 4])]
        static let handFailure: Picture.Image.Failure = Picture.Image.Failure(Trouble.one)
        static let handReveal: Picture.Reveal = Picture.Reveal([Picture.Reveal.Seed(Self.handPoint, rx: 2, ry: 2, size: 2)], key: Threefry.Key(1, 1))
        static let handOutline: [Swift.UInt8] = [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 1, 1, 1, 0, 0, 1, 244, 255, 6, 0, 0, 0, 0, 2, 188]
        static let handFont: ISO.`14496`.`22`.FontFile = ISO.`14496`.`22`.FontFile(
            data: [],
            head: ISO.`14496`.`22`.HeadTable(unitsPerEm: 1000),
            hhea: ISO.`14496`.`22`.HheaTable(ascender: 800, descender: -200, lineGap: 100, advanceWidthMax: 600, numberOfHMetrics: 1),
            hmtx: ISO.`14496`.`22`.HmtxTable(hMetrics: [ISO.`14496`.`22`.LongHorMetric(advanceWidth: 600, leftSideBearing: 0)], leftSideBearings: [], numberOfHMetrics: 1),
            maxp: ISO.`14496`.`22`.MaxpTable(numGlyphs: 1),
            cmap: ISO.`14496`.`22`.CmapTable(version: 0, encodingRecords: [], unicodeMapping: [97: 0]),
            name: ISO.`14496`.`22`.NameTable(format: 0, nameRecords: [], strings: [:]),
            post: ISO.`14496`.`22`.PostTable(version: ISO.`14496`.`22`.Fixed(integer: 3, fraction: 0), italicAngle: 0, underlinePosition: -100, underlineThickness: 50, isFixedPitch: false),
            loca: ISO.`14496`.`22`.LocaTable(offsets: [0, 29]),
            glyf: ISO.`14496`.`22`.GlyfTable(data: Self.handOutline.map { Byte(bitPattern: $0) }, tableOffset: 0)
        )
        static let handText: Typesetting.Text? = {
            do {
                return try Typesetting.Text("a", font: Self.handFont, size: 8)
            } catch {
                return nil
            }
        }()
        static let handTypeset: Typesetting.Plane.Path = Self.handText?.path ?? Typesetting.Plane.Path(subpaths: [])

        enum Trouble: Swift.Error, Swift.Hashable { case one }
        final class Held {}

        @Test
        func `Geometry.Path.init(_:) allocates 2`() {
            // CEILING: The array of subpaths and the array of segments of the new path.
            Self.record("Geometry.Path.init(_:)", expected: 2) { Benchmark.consume(Picture.Plane.Path(Self.handTypeset)) }
        }

        @Test
        func `Picture.Element.stroke(_:_:pen:) allocates 1`() {
            // CEILING: The returned element is an indirect case, one box.
            Self.record("Picture.Element.stroke(_:_:pen:)", expected: 1) { Benchmark.consume(Picture.Element.stroke(Self.pictureInput5, Self.pictureInput36, pen: Self.handPen)) }
        }

        @Test
        func `Picture.Element.image(_:in:scale:samples:sampling:edge:onto:) allocates 6`() {
            // CEILING: The boxed drawing and its list of pictures, the path of the corners and the element box.
            Self.record("Picture.Element.image(_:in:scale:samples:sampling:edge:onto:)", expected: 6) {
                do { Benchmark.consume(try Picture.Element.image(Self.handPicture, in: Self.handRectangle, scale: 1, onto: Self.handCorners)) } catch {}
            }
        }

        @Test
        func `Picture.Glass.Pane.Passage.init(pane:entry:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.init(pane:entry:)", expected: 0) { Benchmark.consume(Picture.Glass.Pane.Passage(pane: Self.handPane, entry: Self.handPassage.entry)) }
        }

        @Test
        func `Picture.Glass.Pane.Passage.init(through:at:for:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.init(through:at:for:)", expected: 0) {
                Benchmark.consume(Picture.Glass.Pane.Passage(through: Self.handPane, at: Self.handPoint, for: Self.handSample))
            }
        }

        @Test
        func `Picture.Glass.Pane.Passage.next(from:along:on:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.next(from:along:on:)", expected: 0) {
                Benchmark.consume(Self.handPassage.next(from: Self.handPassage.entry.point, along: Picture.Glass.Pane.Passage.sight, on: .inside))
            }
        }

        @Test
        func `Picture.Glass.Pane.Passage.offset(of:) makes no allocation`() {
            #expect(Self.handLeaf != nil)
            Self.record("Picture.Glass.Pane.Passage.offset(of:)", expected: 0) { if let leaf = Self.handLeaf { Benchmark.consume(Self.handPassage.offset(of: leaf)) } }
        }

        @Test
        func `Picture.Glass.Pane.Passage.normal makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.normal", expected: 0) { Benchmark.consume(Self.handPassage.normal) }
        }

        @Test
        func `Picture.Glass.Pane.Passage.offset makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.offset", expected: 0) { Benchmark.consume(Self.handPassage.offset) }
        }

        @Test
        func `Picture.Glass.Pane.Passage.length makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.length", expected: 0) { Benchmark.consume(Self.handPassage.length) }
        }

        @Test
        func `Picture.Glass.Pane.Passage.offset(for:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.offset(for:)", expected: 0) { Benchmark.consume(Self.handPassage.offset(for: 1.5)) }
        }

        @Test
        func `Picture.Glass.Pane.Passage.strongest(for:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.Passage.strongest(for:)", expected: 0) { Benchmark.consume(Self.handPassage.strongest(for: 1.5)) }
        }

        @Test
        func `Picture.Glass.Pane.init(_:glass:thickness:boundary:profile:distance:shadows:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.init(_:glass:thickness:boundary:profile:distance:shadows:)", expected: 0) { Benchmark.consume(Picture.Glass.Pane(Self.handRegion, glass: Picture.Glass())) }
        }

        @Test
        func `Picture.Glass.Pane.height(at:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.height(at:)", expected: 0) { Benchmark.consume(Self.handPane.height(at: 1)) }
        }

        @Test
        func `Picture.Glass.Pane.slope(at:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.slope(at:)", expected: 0) { Benchmark.consume(Self.handPane.slope(at: 1)) }
        }

        @Test
        func `Picture.Glass.Pane.normal(at:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.normal(at:)", expected: 0) { Benchmark.consume(Self.handPane.normal(at: Self.handPoint)) }
        }

        @Test
        func `Picture.Glass.Pane.normal(for:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.normal(for:)", expected: 0) { Benchmark.consume(Self.handPane.normal(for: Self.handSample)) }
        }

        @Test
        func `Picture.Glass.Pane.passage(at:) makes no allocation`() {
            Self.record("Picture.Glass.Pane.passage(at:)", expected: 0) { Benchmark.consume(Self.handPane.passage(at: Self.handPoint)) }
        }

        @Test
        func `Picture.Image.Failure.init(_:) allocates 3`() {
            // CEILING: The boxed error and the two closures that compare and hash it.
            Self.record("Picture.Image.Failure.init(_:)", expected: 3) { Benchmark.consume(Picture.Image.Failure(Trouble.one)) }
        }

        @Test
        func `Picture.Image.Failure.error(as:) makes no allocation`() {
            Self.record("Picture.Image.Failure.error(as:)", expected: 0) { Benchmark.consume(Self.handFailure.error(as: Trouble.self)) }
        }

        @Test
        func `Picture.Image.Failure.==(_:_:) makes no allocation`() {
            Self.record("Picture.Image.Failure.==(_:_:)", expected: 0) { Benchmark.consume(Self.handFailure == Self.handFailure) }
        }

        @Test
        func `Picture.Image.Failure.hash(into:) makes no allocation`() {
            Self.record("Picture.Image.Failure.hash(into:)", expected: 0) {
                var hasher = Hasher()
                Self.handFailure.hash(into: &hasher)
                Benchmark.consume(hasher.finalize())
            }
        }

        @Test
        func `Picture.Image.Failure.description allocates 5`() {
            // CEILING: The string of the boxed error, made by reflection.
            Self.record("Picture.Image.Failure.description", expected: 5) { Benchmark.consume(Self.handFailure.description) }
        }

        @Test
        func `Picture.Image.Part.pictures allocates 1`() {
            // CEILING: The returned array of one picture.
            Self.record("Picture.Image.Part.pictures", expected: 1) { Benchmark.consume(Self.handPart.pictures) }
        }

        @Test
        func `Picture.Image.Part.drawing(at:) allocates 2`() {
            // CEILING: The drafted picture: its array and its element box.
            Self.record("Picture.Image.Part.drawing(at:)", expected: 2) { Benchmark.consume(Self.handPart.drawing(at: 0.5)) }
        }

        @Test
        func `Picture.Kept.value(_:make:) allocates 2`() {
            // CEILING: A new store makes the value and its dictionary entry.
            Self.record("Picture.Kept.value(_:make:)", expected: 2) { Benchmark.consume(Picture.Kept().value(Held.self, make: { Held() })) }
        }

        @Test
        func `Picture.Scene.Camera.init(projection:view:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.init(projection:view:)", expected: 0) { if let projection = Self.handProjection { Benchmark.consume(Picture.Scene.Camera(projection: projection)) } }
        }

        @Test
        func `Picture.Scene.Camera.init(projection:pose:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.init(projection:pose:)", expected: 0) {
                if let projection = Self.handProjection { Benchmark.consume(Picture.Scene.Camera(projection: projection, pose: Picture.Scene.Camera.Pose(at: Self.handSpace))) }
            }
        }

        @Test
        func `Picture.Scene.Camera.init(projection:at:yaw:pitch:roll:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.init(projection:at:yaw:pitch:roll:)", expected: 0) {
                if let projection = Self.handProjection { Benchmark.consume(Picture.Scene.Camera(projection: projection, at: Self.handSpace)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.init(projection:around:distance:yaw:pitch:roll:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.init(projection:around:distance:yaw:pitch:roll:)", expected: 0) {
                if let projection = Self.handProjection { Benchmark.consume(Picture.Scene.Camera(projection: projection, around: Self.handSpace, distance: 4)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.init(projection:at:looking:up:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.init(projection:at:looking:up:)", expected: 0) {
                if let projection = Self.handProjection {
                    do { Benchmark.consume(try Picture.Scene.Camera(projection: projection, at: Point::Point<3, Double>([0, 0, 4]), looking: Self.handSpace)) } catch {}
                }
            }
        }

        @Test
        func `Picture.Scene.Camera.looking(at:from:up:projection:) makes no allocation`() {
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.Camera.looking(at:from:up:projection:)", expected: 0) {
                if let projection = Self.handProjection { Benchmark.consume(Picture.Scene.Camera.looking(at: Self.handSpace, from: Point::Point<3, Double>([0, 0, 4]), projection: projection)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.clip(_:in:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.clip(_:in:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.clip(Self.handSpace)) } }
        }

        @Test
        func `Picture.Scene.Camera.normalized(_:in:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.normalized(_:in:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.normalized(Self.handSpace)) } }
        }

        @Test
        func `Picture.Scene.Camera.map(of:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.map(of:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.map(of: Self.handModel)) } }
        }

        @Test
        func `Picture.Scene.Camera.direction(_:in:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.direction(_:in:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.direction(Self.handVector)) } }
        }

        @Test
        func `Picture.Scene.Camera.eye(of:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.eye(of:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.eye(of: Self.handModel)) } }
        }

        @Test
        func `Picture.Scene.Camera.pose makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.pose", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.pose) } }
        }

        @Test
        func `Picture.Scene.Camera.point(under:distance:viewport:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.point(under:distance:viewport:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.point(under: Self.handPoint, distance: 4, viewport: Self.handRectangle)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.placement(at:distance:viewport:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.placement(at:distance:viewport:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.placement(at: Self.handPoint, distance: 4, viewport: Self.handRectangle)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.distance(of:in:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.distance(of:in:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.distance(of: Self.handSpace)) } }
        }

        @Test
        func `Picture.Scene.Camera.distance(at:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.distance(at:)", expected: 0) { if let camera = Self.handCamera { Benchmark.consume(camera.distance(at: 0.5)) } }
        }

        @Test
        func `Picture.Scene.Camera.sight(of:in:viewport:focus:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.sight(of:in:viewport:focus:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.sight(of: Self.handSpace, viewport: Self.handRectangle)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.place(of:in:viewport:beyond:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.place(of:in:viewport:beyond:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.place(of: Self.handSpace, viewport: Self.handRectangle)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.interpolated(to:at:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.interpolated(to:at:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.interpolated(to: Picture.Scene.Camera(projection: camera.projection, view: .translation(Vector([0, 0, -1]))), at: 0.5)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.radius(of:at:in:viewport:) makes no allocation`() {
            #expect(Self.handCamera != nil)
            Self.record("Picture.Scene.Camera.radius(of:at:in:viewport:)", expected: 0) {
                if let camera = Self.handCamera { Benchmark.consume(camera.radius(of: 1, at: Self.handSpace, viewport: Self.handRectangle)) }
            }
        }

        @Test
        func `Picture.Scene.Camera.perspective(fieldOfView:aspect:near:far:depth:view:) makes no allocation`() {
            Self.record("Picture.Scene.Camera.perspective(fieldOfView:aspect:near:far:depth:view:)", expected: 0) {
                Benchmark.consume(Picture.Scene.Camera.perspective(fieldOfView: Self.handFieldOfView, aspect: 1, near: 1, far: 100, depth: .unit))
            }
        }

        @Test
        func `Picture.Scene.Camera.perspective(focal:viewport:near:far:depth:view:) makes no allocation`() {
            Self.record("Picture.Scene.Camera.perspective(focal:viewport:near:far:depth:view:)", expected: 0) {
                Benchmark.consume(Picture.Scene.Camera.perspective(focal: 8, viewport: Self.handRectangle, near: 1, far: 100, depth: .unit))
            }
        }

        @Test
        func `Picture.Scene.Camera.perspective(distance:scale:viewport:near:far:depth:) makes no allocation`() {
            Self.record("Picture.Scene.Camera.perspective(distance:scale:viewport:near:far:depth:)", expected: 0) {
                Benchmark.consume(Picture.Scene.Camera.perspective(distance: 4, scale: 2, viewport: Self.handRectangle, near: 1, far: 100, depth: .unit))
            }
        }

        @Test
        func `Picture.Scene.Camera.perspective(distance:fieldOfView:viewport:near:far:depth:) makes no allocation`() {
            Self.record("Picture.Scene.Camera.perspective(distance:fieldOfView:viewport:near:far:depth:)", expected: 0) {
                Benchmark.consume(Picture.Scene.Camera.perspective(distance: 4, fieldOfView: Self.handFieldOfView, viewport: Self.handRectangle, near: 1, far: 100, depth: .unit))
            }
        }

        @Test
        func `Picture.Scene.position(of:in:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.position(of:in:)", expected: 0) {
                if let scene = Self.handScene { Benchmark.consume(scene.position(of: Self.handSpace, in: Picture.Scene.Model(Mesh<Point::Point<3, Double>>([]), material: .flat(.white)))) }
            }
        }

        @Test
        func `Picture.Scene.position(of:through:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.position(of:through:)", expected: 0) {
                if let scene = Self.handScene { Benchmark.consume(scene.position(of: Self.handSpace, through: scene.camera.map(of: Self.handModel))) }
            }
        }

        @Test
        func `Picture.Scene.point(under:distance:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.point(under:distance:)", expected: 0) { if let scene = Self.handScene { Benchmark.consume(scene.point(under: Self.handPoint, distance: 4)) } }
        }

        @Test
        func `Picture.Scene.placement(at:distance:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.placement(at:distance:)", expected: 0) { if let scene = Self.handScene { Benchmark.consume(scene.placement(at: Self.handPoint, distance: 4)) } }
        }

        @Test
        func `Picture.Scene.sight(of:in:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.sight(of:in:)", expected: 0) {
                if let scene = Self.handScene { Benchmark.consume(scene.sight(of: Self.handSpace, in: Picture.Scene.Model(Mesh<Point::Point<3, Double>>([]), material: .flat(.white)))) }
            }
        }

        @Test
        func `Picture.Scene.projected(_:in:tolerance:) allocates 12`() {
            #expect(Self.handScene != nil)
            // CEILING: The flattened path and, for each subpath, its vertices, points, lines and the returned path.
            Self.record("Picture.Scene.projected(_:in:tolerance:)", expected: 12) {
                if let scene = Self.handScene {
                    do { Benchmark.consume(try scene.projected(Self.pictureInput5, in: Matrix<4, 4, Double>.translation(Vector([0, 0, -4])), tolerance: .quantized(0.5))) } catch {}
                }
            }
        }

        @Test
        func `Picture.Scene.exposure(since:shutter:_:) allocates 2`() {
            #expect(Self.handScene != nil)
            // CEILING: The returned picture array and its element box.
            Self.record("Picture.Scene.exposure(since:shutter:_:)", expected: 2) { if let scene = Self.handScene { Benchmark.consume(scene.exposure(since: scene, Self.pictureInput43)) } }
        }

        @Test
        func `Picture.Scene.smear(since:) makes no allocation`() {
            #expect(Self.handScene != nil)
            Self.record("Picture.Scene.smear(since:)", expected: 0) { if let scene = Self.handScene { Benchmark.consume(scene.smear(since: scene)) } }
        }

        @Test
        func `Picture.Shape.Stroke.init(_:pen:) makes no allocation`() {
            Self.record("Picture.Shape.Stroke.init(_:pen:)", expected: 0) { Benchmark.consume(Picture.Shape.Stroke(Self.pictureInput36, pen: Self.handPen)) }
        }

        @Test
        func `Picture.Shape.Stroke.outline(of:tolerance:) allocates 21`() {
            // CEILING: The offset sides, joins and caps of the stroked outline and the returned path.
            Self.record("Picture.Shape.Stroke.outline(of:tolerance:)", expected: 21) {
                do { Benchmark.consume(try Self.handStroke.outline(of: Self.pictureInput5, tolerance: .quantized(0.5))) } catch {}
            }
        }

        @Test
        func `Picture.Smear.init(from:to:length:most:) makes no allocation`() {
            Self.record("Picture.Smear.init(from:to:length:most:)", expected: 0) { Benchmark.consume(Picture.Smear(from: Self.handAnchors, to: Self.handAnchors, length: 1, most: 4)) }
        }

        @Test
        func `Typesetting.Text.shape(_:) allocates 6`() {
            #expect(Self.handText != nil)
            // CEILING: The joined path of the text and the path it is converted to.
            Self.record("Typesetting.Text.shape(_:)", expected: 6) { if let text = Self.handText { Benchmark.consume(text.shape(Picture.Shape.Fill(.solid(.white)))) } }
        }

        @Test
        func `Typesetting.Text.placed(_:at:anchor:level:) allocates 9`() {
            #expect(Self.handText != nil)
            // CEILING: The shape of the text, its boxed element, the group array and the group box.
            Self.record("Typesetting.Text.placed(_:at:anchor:level:)", expected: 9) {
                if let text = Self.handText { Benchmark.consume(text.placed(Picture.Shape.Fill(.solid(.white)), at: Self.handPoint)) }
            }
        }

        @Test
        func `Typesetting.Text.bounds(at:anchor:level:) allocates 8`() {
            #expect(Self.handText != nil)
            // CEILING: The joined path of the text and its moved copy.
            Self.record("Typesetting.Text.bounds(at:anchor:level:)", expected: 8) { if let text = Self.handText { Benchmark.consume(text.bounds(at: Self.handPoint)) } }
        }

        @Test
        func `Typesetting.Text.centered(_:at:anchor:top:) allocates 9`() {
            #expect(Self.handText != nil)
            // CEILING: The shape of the text, its boxed element, the group array and the group box.
            Self.record("Typesetting.Text.centered(_:at:anchor:top:)", expected: 9) {
                if let text = Self.handText { Benchmark.consume(text.centered(Picture.Shape.Fill(.solid(.white)), at: Self.handPoint)) }
            }
        }

        @Test
        func `Typesetting.Text.wrapped(radius:start:anchor:level:) allocates 2`() {
            #expect(Self.handText != nil)
            // CEILING: The arrays the returned picture is made of.
            Self.record("Typesetting.Text.wrapped(radius:start:anchor:level:)", expected: 2) { if let text = Self.handText { Benchmark.consume(text.wrapped(radius: 8)) } }
        }

        @Test
        func `Picture.Reveal.outline(_:inset:) allocates 1`() {
            // CEILING: The returned array of points.
            Self.record("Picture.Reveal.outline(_:inset:)", expected: 1) { Benchmark.consume(Self.handReveal.outline(0)) }
        }
    }
#endif
