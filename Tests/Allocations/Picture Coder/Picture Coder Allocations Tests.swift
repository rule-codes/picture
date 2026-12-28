#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Direction
    import Geometry
    import Matrix
    import Picture
    import Picture_Coder
    import Point
    import Projection
    import Raster
    import Testing
    import Threefry
    import Vector
    import W3C_Compositing

    extension Allocations {
        static let writer: Picture.Coder.Writer = Picture.Coder.Writer()
        static let black: Picture.Color = Picture.Color.black
        static let picture1: Picture.Coder.Writer = Picture.Coder.Writer()
        static let picture3: Swift.UInt64 = 1
        static let picture4: Cardinal = 1
        static let picture5: Swift.Double = 1.5

        @Test
        func `Picture.Coder.Writer.cardinal(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.cardinal(_:)", expected: 1) { Benchmark.consume(copy.cardinal(Self.picture4)) }
        }

        @Test
        func `Picture.Coder.Writer.count(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.count(_:)", expected: 1) { Benchmark.consume(copy.count(Self.picture4)) }
        }

        @Test
        func `Picture.Coder.Writer.digesting() allocates 1`() {
            Self.record("Picture.Coder.Writer.digesting()", expected: 1) { Benchmark.consume(Picture.Coder.Writer.digesting()) }
        }

        @Test
        func `Picture.Coder.Writer.double(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.double(_:)", expected: 1) { Benchmark.consume(copy.double(Self.picture5)) }
        }

        @Test
        func `Picture.Coder.Writer.number(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.number(_:)", expected: 1) { Benchmark.consume(copy.number(Self.picture3)) }
        }

        @Test
        func `Picture.Coder.Writer.color(_:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.color(_:)", expected: 1) { Benchmark.consume(copy.color(Self.black)) }
        }

        @Test
        func `Picture.Coder.Writer.write(_: Value) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.write(_: Value)", expected: 1) {
                do { try copy.write(Self.black) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.write(_: [Value]) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.write(_: [Value])", expected: 1) {
                do { try copy.write([Self.black]) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Color.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Color.write(into:)", expected: 1) {
                do { try Self.black.write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Glass.Shadow.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Glass.Shadow.write(into:)", expected: 1) {
                do { try Picture.Glass.Shadow().write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Glass.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Glass.write(into:)", expected: 1) {
                do { try Picture.Glass().write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Gradient.Stop.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Gradient.Stop.write(into:)", expected: 1) {
                do { try Picture.Gradient.Stop(offset: 0, color: Self.black).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Layer.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Layer.write(into:)", expected: 1) {
                do { try Picture.Layer(Picture.empty).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Paint.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Paint.write(into:)", expected: 1) {
                do { try Picture.Paint.solid(Self.black).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Shape.Fill.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.Shape.Fill.write(into:)", expected: 1) {
                do { try Picture.Shape.Fill(.solid(Self.black)).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.write(into:) allocates 1`() {
            var copy = Self.writer
            Self.record("Picture.write(into:)", expected: 1) {
                do { try Picture.empty.write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        static let coderInput1: Picture.Coder.Writer = Picture.Coder.Writer()
        static let coderInput6: Geometry<Swift.Double, Picture.Space>.Point<2> = Geometry<Double, Picture.Space>.Point<2>.zero
        static let coderInput7: Picture.Plane.Point<2> = Self.coderInput6
        static let coderInput8: Swift.Double = 1.5
        static let coderInput9: Geometry<Swift.Double, Picture.Space>.Path = Geometry<Double, Picture.Space>.Path.circle(center: Self.coderInput7, radius: Self.coderInput8)
        static let coderInput10: Picture.Plane.Path = Self.coderInput9
        static let coderInput11: Picture.Clip = Picture.Clip(Self.coderInput10)
        static let coderInput3: Byte = Byte(bitPattern: 1)
        static let coderInput4: Swift.ArraySlice<Byte> = [Self.coderInput3]
        static let coderInput12: Picture.Coder.Part<Picture> = Picture.Coder.Part<Picture>()
        static let coderInput31: W3C.Compositing.Operator = W3C.Compositing.Operator.clear
        static let coderInput30: W3C.Compositing.BlendMode = W3C.Compositing.BlendMode.normal
        static let coderInput36: Refraction.Index<Swift.Double> = Refraction.Index<Double>.vacuum
        static let coderInput37: Refraction.Cauchy<Swift.Double> = Refraction.Cauchy<Double>(index: Self.coderInput36)
        static let coderInput15: Swift.UInt64 = 1
        static let coderInput29: Threefry.Key = Threefry.Key(Self.coderInput15, Self.coderInput15)
        static let coderInput35: Mesh<Point::Point<3, Swift.Double>> = Mesh<Point::Point<3, Double>>.empty
        static let coderInput23: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        static let coderInput24: Picture.Pixel = Self.coderInput23
        static let coderInput21: Point::Point<3, Swift.Double> = Point::Point<3, Double>(x: Self.coderInput8, y: Self.coderInput8, z: Self.coderInput8)
        static let coderInput16: Cardinal = 1
        static let coderInput32: Raster<Picture.Pixel> = Raster<Picture.Pixel>(width: Self.coderInput16, height: Self.coderInput16) { _, _ in Self.coderInput24 } ?? .empty
        static let coderInput25: Geometry<Swift.Double, Picture.Space>.Orthotope<2> = Geometry<Double, Picture.Space>.Orthotope<2>.unit
        static let coderInput26: Geometry<Swift.Double, Picture.Space>.Rectangle = Self.coderInput25
        static let coderInput27: Picture.Plane.Rectangle = Self.coderInput26
        static let coderInput38: Studio::Studio<3, Swift.Double> = Studio::Studio<3, Double>.dark
        static let coderInput39: Picture.Studio = Self.coderInput38
        static let coderInput40: Picture.Coder = Picture.Coder()
        static let coderInput43: Picture.Shape = Picture.Shape(Self.coderInput10)
        static let coderInput44: Picture.Element = Picture.Element.shape(Self.coderInput43)
        static let coderInput2: Picture = Picture.empty
        static let coderInput53: Picture.Image.Part = Picture.Image.Part(Self.coderInput2, in: Self.coderInput27, scale: Self.coderInput8)
        static let coderInput17: Swift.Float = 1.5
        static let coderInput22: Picture.Color = Picture.Color.black
        static let coderInput47: Picture.Gradient.Stop = Picture.Gradient.Stop(offset: Self.coderInput17, color: Self.coderInput22)
        static let coderInput48: [Picture.Gradient.Stop] = [Self.coderInput47]
        static let coderInput49: Picture.Gradient = Picture.Gradient(Self.coderInput48)
        static let coderInput57: Picture.Paint.Radial = Picture.Paint.Radial(center: Self.coderInput7, radius: Self.coderInput8, Self.coderInput49)
        static let coderInput61: Picture.Scene.Material = Picture.Scene.Material.flat(Self.coderInput22)
        static let coderInput65: Picture.Scene.Model = Picture.Scene.Model(Self.coderInput35, material: Self.coderInput61)
        static let coderInput66: Picture.Shape = Picture.Shape(Self.coderInput10)
        static let coderInput68: Picture.Sprites.Sprite = Picture.Sprites.Sprite(center: Self.coderInput7, radius: Self.coderInput8, color: Self.coderInput22)
        static let coderInput69: [Picture.Sprites.Sprite] = [Self.coderInput68]
        static let coderInput70: Picture.Sprites = Picture.Sprites(Self.coderInput69)

        @Test
        func `Picture.Clip.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Clip.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput11.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Coder.Part.parse(_:) allocates 1`() {
            var argument1 = Self.coderInput4
            // CEILING: The reader's table of the drawing kinds it reads: one allocation.
            Self.record("Picture.Coder.Part.parse(_:)", expected: 1) { do { Benchmark.consume(try Self.coderInput12.parse(&argument1)) } catch {} }
        }

        @Test
        func `Picture.Coder.Writer.operator(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.`operator`(_:)", expected: 1) { Benchmark.consume(copy.`operator`(Self.coderInput31)) }
        }

        @Test
        func `Picture.Coder.Writer.blend(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.blend(_:)", expected: 1) { Benchmark.consume(copy.blend(Self.coderInput30)) }
        }

        @Test
        func `Picture.Coder.Writer.cauchy(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.cauchy(_:)", expected: 1) { Benchmark.consume(copy.cauchy(Self.coderInput37)) }
        }

        @Test
        func `Picture.Coder.Writer.key(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.key(_:)", expected: 1) { Benchmark.consume(copy.key(Self.coderInput29)) }
        }

        @Test
        func `Picture.Coder.Writer.mesh(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.mesh(_:)", expected: 1) { Benchmark.consume(copy.mesh(Self.coderInput35)) }
        }

        @Test
        func `Picture.Coder.Writer.path(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.path(_:)", expected: 1) { Benchmark.consume(copy.path(Self.coderInput10)) }
        }

        @Test
        func `Picture.Coder.Writer.pixel(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.pixel(_:)", expected: 1) { Benchmark.consume(copy.pixel(Self.coderInput24)) }
        }

        @Test
        func `Picture.Coder.Writer.point(_: Picture.Plane.Point<2>) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.point(_: Picture.Plane.Point<2>)", expected: 1) { Benchmark.consume(copy.point(Self.coderInput7)) }
        }

        @Test
        func `Picture.Coder.Writer.point(_: Point::Point<3, Double>) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.point(_: Point::Point<3, Double>)", expected: 1) { Benchmark.consume(copy.point(Self.coderInput21)) }
        }

        @Test
        func `Picture.Coder.Writer.raster(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.raster(_:)", expected: 1) { Benchmark.consume(copy.raster(Self.coderInput32)) }
        }

        @Test
        func `Picture.Coder.Writer.rectangle(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.rectangle(_:)", expected: 1) { Benchmark.consume(copy.rectangle(Self.coderInput27)) }
        }

        @Test
        func `Picture.Coder.Writer.studio(_:) allocates 1`() {
            var copy = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Coder.Writer.studio(_:)", expected: 1) { Benchmark.consume(copy.studio(Self.coderInput39)) }
        }

        @Test
        func `Picture.Coder.parse(_:) allocates 1`() {
            var argument1 = Self.coderInput4
            // CEILING: The reader's table of the drawing kinds it reads: one allocation.
            Self.record("Picture.Coder.parse(_:)", expected: 1) { do { Benchmark.consume(try Self.coderInput40.parse(&argument1)) } catch {} }
        }

        @Test
        func `Picture.Element.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Element.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput44.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Image.Part.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Image.Part.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput53.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Paint.Radial.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Paint.Radial.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput57.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Scene.Model.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Scene.Model.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput65.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Shape.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Shape.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput66.write(into: &argument1)) } catch {} }
        }

        @Test
        func `Picture.Sprites.write(into:) allocates 1`() {
            var argument1 = Self.coderInput1
            // CEILING: The bytes written into an empty buffer, which the writer keeps: one allocation.
            Self.record("Picture.Sprites.write(into:)", expected: 1) { do { Benchmark.consume(try Self.coderInput70.write(into: &argument1)) } catch {} }
        }

        static let handRectangle: Picture.Plane.Rectangle = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 8)
        static let handPen: Picture.Plane.Path.Stroke = Picture.Plane.Path.Stroke(width: .quantized(2), join: .round, cap: .round)
        static let handZeros: [Byte] = [Byte](repeating: Byte(bitPattern: 0), count: 256)
        static let handBytes: [Byte] = {
            do {
                return try Picture.empty.bytes()
            } catch {
                return []
            }
        }()
        static let handProjection: Projection<Swift.Double>? = {
            do {
                return try Projection<Double>(.perspective, left: -1, right: 1, bottom: -1, top: 1, near: 1, far: 100, depth: .unit)
            } catch {
                return nil
            }
        }()

        @Test
        func `Picture.Coder.Part.init(drawings:) allocates 1`() {
            // CEILING: The array of the drawing kinds it stores.
            Self.record("Picture.Coder.Part.init(drawings:)", expected: 1) { Benchmark.consume(Picture.Coder.Part<Picture.Color>(drawings: Picture.Image.Part.self)) }
        }

        @Test
        func `Picture.Coder.init(drawings:) allocates 1`() {
            // CEILING: The array of the drawing kinds it stores.
            Self.record("Picture.Coder.init(drawings:)", expected: 1) { Benchmark.consume(Picture.Coder(drawings: Picture.Image.Part.self)) }
        }

        @Test
        func `Picture.Coder.Reader.init(_:drawings:) allocates 1`() {
            // CEILING: The dictionary of the drawing kinds it stores.
            Self.record("Picture.Coder.Reader.init(_:drawings:)", expected: 1) { Benchmark.consume(Picture.Coder.Reader(Self.handZeros[...], drawings: Picture.Image.Part.self)) }
        }

        @Test
        func `Picture.Coder.Reader.vector(_:) makes no allocation`() {
            let copy = Picture.Coder.Reader(Self.handZeros[...], drawings: Picture.Image.Part.self)
            Self.record("Picture.Coder.Reader.vector(_:)", expected: 0) {
                var reader = copy
                do { Benchmark.consume(try reader.vector(Vector<3, Double>.self)) } catch {}
            }
        }

        @Test
        func `Picture.Coder.Reader.matrix(_:) makes no allocation`() {
            let copy = Picture.Coder.Reader(Self.handZeros[...], drawings: Picture.Image.Part.self)
            Self.record("Picture.Coder.Reader.matrix(_:)", expected: 0) {
                var reader = copy
                do { Benchmark.consume(try reader.matrix(Matrix<3, 3, Double>.self)) } catch {}
            }
        }

        @Test
        func `Picture.Coder.Writer.vector(_:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.vector(_:)", expected: 0) {
                copy.vector(Vector<3, Double>([1, 2, 3]))
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.matrix(_:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.matrix(_:)", expected: 0) {
                copy.matrix(Matrix<3, 3, Double>.identity)
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.segment(_:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.segment(_:)", expected: 0) {
                copy.segment(.line(.init(start: Picture.Plane.Point<2>([0, 0]), end: Picture.Plane.Point<2>([1, 1]))))
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.pen(_:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.pen(_:)", expected: 0) {
                copy.pen(Self.handPen)
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.region(_:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Coder.Writer.region(_:)", expected: 0) {
                copy.region(.rectangle(Self.handRectangle, radius: 2))
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Coder.Writer.projection(_:) makes no allocation`() {
            var copy = Self.writer
            #expect(Self.handProjection != nil)
            Self.record("Picture.Coder.Writer.projection(_:)", expected: 0) {
                if let projection = Self.handProjection { copy.projection(projection) }
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.init(bytes:drawings:) allocates 1`() {
            // CEILING: The dictionary of the drawing kinds of its reader.
            Self.record("Picture.init(bytes:drawings:)", expected: 1) { do { Benchmark.consume(try Picture(bytes: Self.handBytes, drawings: Picture.Image.Part.self)) } catch {} }
        }

        @Test
        func `Picture.Glass.Pane.write(into:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Glass.Pane.write(into:)", expected: 0) {
                do { try Picture.Glass.Pane(.rectangle(Self.handRectangle, radius: 2), glass: Picture.Glass()).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Shape.Stroke.write(into:) makes no allocation`() {
            var copy = Self.writer
            Self.record("Picture.Shape.Stroke.write(into:)", expected: 0) {
                do { try Picture.Shape.Stroke(.solid(.white), pen: Self.handPen).write(into: &copy) } catch {}
                Benchmark.consume(copy)
            }
        }

        @Test
        func `Picture.Scene.write(into:) makes no allocation`() {
            var copy = Self.writer
            #expect(Self.handProjection != nil)
            Self.record("Picture.Scene.write(into:)", expected: 0) {
                if let projection = Self.handProjection {
                    do { try Picture.Scene(camera: Picture.Scene.Camera(projection: projection), viewport: Self.handRectangle, models: []).write(into: &copy) } catch {}
                }
                Benchmark.consume(copy)
            }
        }
    }
#endif
