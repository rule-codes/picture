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
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let bytes: Raster<Pixel::Pixel.BGRA> = Raster<Pixel::Pixel.BGRA>(
            width: 1,
            height: 1,
            repeating: Pixel::Pixel.BGRA(linear: Self.picture1, green: Self.picture1, blue: Self.picture1, alpha: Self.picture1)
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture1: Swift.Float = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture2: Picture.Color = Picture.Color.black
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture3: Swift.Double = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture8: Picture = Picture.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture12: Picture.Glow = Picture.Glow(deviation: Self.picture3, strength: Self.picture3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture13: Picture.Gradient.Stop = Picture.Gradient.Stop(offset: Self.picture1, color: Self.picture2)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture14: [Picture.Gradient.Stop] = [Self.picture13]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture18: [Picture.Color] = [Self.picture2]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture19: Cardinal = 1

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

        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput1: Geometry<Swift.Double, Picture.Space>.Point<2> = Geometry<Double, Picture.Space>.Point<2>.zero
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput2: Picture.Plane.Point<2> = Self.pictureInput1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput3: Swift.Double = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput17: Picture.Corners = Picture.Corners.capsule
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput14: Geometry<Swift.Double, Picture.Space>.Orthotope<2> = Geometry<Double, Picture.Space>.Orthotope<2>.unit
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput15: Geometry<Swift.Double, Picture.Space>.Rectangle = Self.pictureInput14
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput16: Picture.Plane.Rectangle = Self.pictureInput15
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput7: Picture.Color = Picture.Color.black
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput4: Geometry<Swift.Double, Picture.Space>.Path = Geometry<Double, Picture.Space>.Path.circle(center: Self.pictureInput2, radius: Self.pictureInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput5: Picture.Plane.Path = Self.pictureInput4
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput36: Picture.Paint = Picture.Paint.solid(Self.pictureInput7)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput41: Picture = Picture.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput37: Geometry<Swift.Double, Picture.Space>.Path.Stroke.Join = Geometry<Double, Picture.Space>.Path.Stroke.Join.round
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput38: Picture.Plane.Path.Stroke.Join = Self.pictureInput37
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput39: Geometry<Swift.Double, Picture.Space>.Path.Stroke.Cap = Geometry<Double, Picture.Space>.Path.Stroke.Cap.butt
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput40: Picture.Plane.Path.Stroke.Cap = Self.pictureInput39
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput42: Picture.Framing = Picture.Framing(focus: Self.pictureInput2, center: Self.pictureInput2)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput28: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput43: Picture.Exposure = Picture.Exposure.samples(Self.pictureInput28)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput68: Picture.Image.Part = Picture.Image.Part(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput71: Picture.Renderer = Picture.Renderer.absent
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput76: Picture.Image.Source = Picture.Image.Source(Self.pictureInput41, in: Self.pictureInput16, scale: Self.pictureInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput77: Matrix<3, 3, Swift.Double> = Matrix<3, 3, Double>.zero
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput78: Picture.Transform = Picture.Transform(at: Self.pictureInput2)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput47: Byte = Byte(bitPattern: 1)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput79: [Byte] = [Self.pictureInput47]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput80: ISO.`14496`.`22`.HeadTable = ISO.`14496`.`22`.HeadTable()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput81: Swift.Int16 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput82: Swift.UInt16 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput83: ISO.`14496`.`22`.HheaTable = ISO.`14496`.`22`.HheaTable(
            ascender: Self.pictureInput81,
            descender: Self.pictureInput81,
            lineGap: Self.pictureInput81,
            advanceWidthMax: Self.pictureInput82,
            numberOfHMetrics: Self.pictureInput82
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput84: ISO.`14496`.`22`.LongHorMetric = ISO.`14496`.`22`.LongHorMetric(advanceWidth: Self.pictureInput82, leftSideBearing: Self.pictureInput81)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput85: [ISO.`14496`.`22`.LongHorMetric] = [Self.pictureInput84]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput86: [Swift.Int16] = [Self.pictureInput81]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput87: ISO.`14496`.`22`.HmtxTable = ISO.`14496`.`22`.HmtxTable(
            hMetrics: Self.pictureInput85,
            leftSideBearings: Self.pictureInput86,
            numberOfHMetrics: Self.pictureInput82
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput88: ISO.`14496`.`22`.MaxpTable = ISO.`14496`.`22`.MaxpTable(numGlyphs: Self.pictureInput82)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput89: ISO.`14496`.`22`.PlatformID = ISO.`14496`.`22`.PlatformID.unicode
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput11: Swift.UInt32 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput90: ISO.`14496`.`22`.EncodingRecord = ISO.`14496`.`22`.EncodingRecord(
            platformID: Self.pictureInput89,
            encodingID: Self.pictureInput82,
            subtableOffset: Self.pictureInput11
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput91: [ISO.`14496`.`22`.EncodingRecord] = [Self.pictureInput90]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput92: [Swift.UInt32: Swift.UInt16] = [Self.pictureInput11: Self.pictureInput82]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput93: ISO.`14496`.`22`.CmapTable = ISO.`14496`.`22`.CmapTable(
            version: Self.pictureInput82,
            encodingRecords: Self.pictureInput91,
            unicodeMapping: Self.pictureInput92
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput94: ISO.`14496`.`22`.NameID = ISO.`14496`.`22`.NameID.copyright
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput95: ISO.`14496`.`22`.NameRecord = ISO.`14496`.`22`.NameRecord(
            platformID: Self.pictureInput89,
            encodingID: Self.pictureInput82,
            languageID: Self.pictureInput82,
            nameID: Self.pictureInput94,
            length: Self.pictureInput82,
            stringOffset: Self.pictureInput82
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput96: [ISO.`14496`.`22`.NameRecord] = [Self.pictureInput95]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput12: Swift.String = "a"
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput97: [ISO.`14496`.`22`.NameID: Swift.String] = [Self.pictureInput94: Self.pictureInput12]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput98: ISO.`14496`.`22`.NameTable = ISO.`14496`.`22`.NameTable(
            format: Self.pictureInput82,
            nameRecords: Self.pictureInput96,
            strings: Self.pictureInput97
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput99: ISO.`14496`.`22`.Fixed = ISO.`14496`.`22`.Fixed(integer: Self.pictureInput81, fraction: Self.pictureInput82)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput100: Swift.Bool = true
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput101: ISO.`14496`.`22`.PostTable = ISO.`14496`.`22`.PostTable(
            version: Self.pictureInput99,
            italicAngle: Self.pictureInput3,
            underlinePosition: Self.pictureInput81,
            underlineThickness: Self.pictureInput81,
            isFixedPitch: Self.pictureInput100
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput102: ISO.`14496`.`22`.FontFile = ISO.`14496`.`22`.FontFile(
            data: Self.pictureInput79,
            head: Self.pictureInput80,
            hhea: Self.pictureInput83,
            hmtx: Self.pictureInput87,
            maxp: Self.pictureInput88,
            cmap: Self.pictureInput93,
            name: Self.pictureInput98,
            post: Self.pictureInput101
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput103: Picture.Ink = Picture.Ink(font: Self.pictureInput102, size: Self.pictureInput3, color: Self.pictureInput7)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput107: Picture.Surface = Picture.Surface.fill(Self.pictureInput7)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput108: Picture.Plate = Picture.Plate(surface: Self.pictureInput107, corners: Self.pictureInput17)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput111: Picture.Reveal.Seed = Picture.Reveal.Seed(Self.pictureInput2, rx: Self.pictureInput3, ry: Self.pictureInput3, size: Self.pictureInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput112: [Picture.Reveal.Seed] = [Self.pictureInput111]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput21: Swift.UInt64 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput22: Threefry.Key = Threefry.Key(Self.pictureInput21, Self.pictureInput21)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput113: Picture.Reveal = Picture.Reveal(Self.pictureInput112, key: Self.pictureInput22)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput115: [Swift.Double] = [Self.pictureInput3]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput139: Picture.Smear = Picture.Smear()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput8: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput9: Picture.Pixel = Self.pictureInput8
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput72: Raster<Picture.Pixel> = Raster<Picture.Pixel>(width: Self.pictureInput28, height: Self.pictureInput28, repeating: Self.pictureInput9)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput73: Picture.Image = Picture.Image(Self.pictureInput72)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput144: Picture.Effect.Blur = Picture.Effect.Blur(deviation: Self.pictureInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput145: Picture.Effect = Picture.Effect.blur(Self.pictureInput144)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput146: [Picture.Effect] = [Self.pictureInput145]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pictureInput147: Picture.Clip = Picture.Clip(Self.pictureInput5)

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
    }
#endif
