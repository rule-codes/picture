#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Direction
    import Geometry
    import Matrix
    import Picture
    import Picture_Coder
    import Point
    import Raster
    import Testing
    import Threefry
    import W3C_Compositing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let writer: Picture.Coder.Writer = Picture.Coder.Writer()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let black: Picture.Color = Picture.Color.black
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture1: Picture.Coder.Writer = Picture.Coder.Writer()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture3: Swift.UInt64 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture4: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture5: Swift.Double = 1.5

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

        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput1: Picture.Coder.Writer = Picture.Coder.Writer()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput6: Geometry<Swift.Double, Picture.Space>.Point<2> = Geometry<Double, Picture.Space>.Point<2>.zero
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput7: Picture.Plane.Point<2> = Self.coderInput6
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput8: Swift.Double = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput9: Geometry<Swift.Double, Picture.Space>.Path = Geometry<Double, Picture.Space>.Path.circle(center: Self.coderInput7, radius: Self.coderInput8)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput10: Picture.Plane.Path = Self.coderInput9
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput11: Picture.Clip = Picture.Clip(Self.coderInput10)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput3: Byte = Byte(bitPattern: 1)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput4: Swift.ArraySlice<Byte> = [Self.coderInput3]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput12: Picture.Coder.Part<Picture> = Picture.Coder.Part<Picture>()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput31: W3C.Compositing.Operator = W3C.Compositing.Operator.clear
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput30: W3C.Compositing.BlendMode = W3C.Compositing.BlendMode.normal
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput36: Refraction.Index<Swift.Double> = Refraction.Index<Double>.vacuum
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput37: Refraction.Cauchy<Swift.Double> = Refraction.Cauchy<Double>(index: Self.coderInput36)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput15: Swift.UInt64 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput29: Threefry.Key = Threefry.Key(Self.coderInput15, Self.coderInput15)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput35: Mesh<Point::Point<3, Swift.Double>> = Mesh<Point::Point<3, Double>>.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput23: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput24: Picture.Pixel = Self.coderInput23
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput21: Point::Point<3, Swift.Double> = Point::Point<3, Double>(x: Self.coderInput8, y: Self.coderInput8, z: Self.coderInput8)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput16: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput32: Raster<Picture.Pixel> = Raster<Picture.Pixel>(width: Self.coderInput16, height: Self.coderInput16, repeating: Self.coderInput24)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput25: Geometry<Swift.Double, Picture.Space>.Orthotope<2> = Geometry<Double, Picture.Space>.Orthotope<2>.unit
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput26: Geometry<Swift.Double, Picture.Space>.Rectangle = Self.coderInput25
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput27: Picture.Plane.Rectangle = Self.coderInput26
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput38: Studio::Studio<3, Swift.Double> = Studio::Studio<3, Double>.dark
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput39: Picture.Studio = Self.coderInput38
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput40: Picture.Coder = Picture.Coder()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput43: Picture.Shape = Picture.Shape(Self.coderInput10)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput44: Picture.Element = Picture.Element.shape(Self.coderInput43)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput2: Picture = Picture.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput53: Picture.Image.Part = Picture.Image.Part(Self.coderInput2, in: Self.coderInput27, scale: Self.coderInput8)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput17: Swift.Float = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput22: Picture.Color = Picture.Color.black
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput47: Picture.Gradient.Stop = Picture.Gradient.Stop(offset: Self.coderInput17, color: Self.coderInput22)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput48: [Picture.Gradient.Stop] = [Self.coderInput47]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput49: Picture.Gradient = Picture.Gradient(Self.coderInput48)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput57: Picture.Paint.Radial = Picture.Paint.Radial(center: Self.coderInput7, radius: Self.coderInput8, Self.coderInput49)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput61: Picture.Scene.Material = Picture.Scene.Material.flat(Self.coderInput22)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput65: Picture.Scene.Model = Picture.Scene.Model(Self.coderInput35, material: Self.coderInput61)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput66: Picture.Shape = Picture.Shape(Self.coderInput10)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput68: Picture.Sprites.Sprite = Picture.Sprites.Sprite(center: Self.coderInput7, radius: Self.coderInput8, color: Self.coderInput22)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput69: [Picture.Sprites.Sprite] = [Self.coderInput68]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let coderInput70: Picture.Sprites = Picture.Sprites(Self.coderInput69)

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
    }
#endif
