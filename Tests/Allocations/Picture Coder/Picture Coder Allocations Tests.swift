#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Picture
    import Picture_Coder
    import Testing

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
    }
#endif
