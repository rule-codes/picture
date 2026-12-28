#if WebGPU
    import Synchronization

    extension Fixture {
        struct Tally: Sendable {
            var waiting = 0
            var failed = 0
            var passed = 0
            var apart: Float = 0
            var held = 0
        }
    }

    extension Fixture.Tally {
        // SAFETY: a Mutex, not an actor: the page asks for the counts through a C function that cannot wait; each closure under it only counts.
        static let shared = Mutex(Self())
    }
#endif
