#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_Cache
    import Picture
    import Picture_Coder
    import Picture_Store
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput1: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput2: Path::Path = Path::Path(count: Self.storeInput1, initializingWith: { _ in })
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput3: File.Path = Self.storeInput2
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput4: File.Directory = File.Directory(Self.storeInput3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput5: File.Cache = File.Cache(Self.storeInput4)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput6: Swift.String = "a"
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput10: Picture.Store = Picture.Store(Self.storeInput5, edition: Self.storeInput6)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput7: Picture = Picture.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput8: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let storeInput9: Picture.Pixel = Self.storeInput8

        @Test
        func `Picture.Store.key(_:width:height:over:form:) allocates 2`() {
            // CEILING: The writer's block of bytes it hashes from, and the key's own text: two allocations.
            Self.record("Picture.Store.key(_:width:height:over:form:)", expected: 2) {
                Benchmark.consume(Self.storeInput10.key(Self.storeInput7, width: Self.storeInput1, height: Self.storeInput1, over: Self.storeInput9, form: Self.storeInput6))
            }
        }
    }
#endif
