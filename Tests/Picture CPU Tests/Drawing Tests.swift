import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `Drawing answered in pure Swift gives the frames the renderer draws, and keeps the images it drew` {}
}

#if CPU && Drawing
    import Dependency
    import Picture
    import Picture_Drawing
    import Synchronization

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`Drawing answered in pure Swift gives the frames the renderer draws, and keeps the images it drew` {
        typealias Tests = `Picture CPU Tests`

        @Test(.timeLimit(.minutes(1)))
        func `A frame asked for as working pixels holds what the renderer draws, and as encoded pixels its encoding`() async throws {
            let drawing = Picture.Drawing.cpu
            for (name, picture) in `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.recipes(
                `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
            ).sorted(by: { $0.key < $1.key }) {
                var plain = Tests.canvas(24, 20)
                try Picture.Renderer.cpu.render(picture, into: &plain)
                let working = try await drawing.draw(picture, width: 24, height: 20, over: .transparent, as: .working)
                #expect(working.pixels == .working(plain), "\(name)")
                #expect(working.left.isEmpty)
                let encoded = try await drawing.draw(picture, width: 24, height: 20, over: .transparent, as: .encoded)
                #expect(encoded.pixels == .encoded(plain.map { Pixel::Pixel.BGRA($0) }), "\(name)")
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Frames drawn through one answer, one after another and all at once, draw each distinct source once`() async throws {
            for recipe in `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.recipes(
                `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
            ).keys.sorted() {
                let count = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
                let picture = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.recipes(count)[recipe] ?? .empty
                let drawing = Picture.Drawing.cpu
                let first = try await drawing.draw(picture, width: 24, height: 20, over: .transparent, as: .working)
                #expect(count.value == 2, "recipe \(recipe) drew its two distinct sources \(count.value) times")
                let again = try await withThrowingTaskGroup(of: Picture.Drawing.Frame.self) { group in
                    for _ in 0..<4 {
                        group.addTask { try await drawing.draw(picture, width: 24, height: 20, over: .transparent, as: .working) }
                    }
                    var frames: [Picture.Drawing.Frame] = []
                    for try await frame in group { frames.append(frame) }
                    return frames
                }
                #expect(again.allSatisfy { $0 == first })
                #expect(count.value == 2, "recipe \(recipe) drew its two distinct sources \(count.value) times")
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Until a launch chooses an answer, drawing fails as absent`() async {
            @Dependency(\.drawing) var drawing
            await #expect(throws: Picture.Renderer.Error.self) {
                try await drawing.draw(.empty, width: 4, height: 4, over: .transparent, as: .working)
            }
        }
    }

    extension `Picture CPU Tests`.`Drawing answered in pure Swift gives the frames the renderer draws, and keeps the images it drew` {
        final class Mark {}

        static func marked(_ count: `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count) -> Picture.Making {
            Picture.Making { kept in
                _ = kept.value { () -> Mark in
                    count.drawn.add(1, ordering: .sequentiallyConsistent)
                    return Mark()
                }
                return [Tests.fill(Tests.rectangle(0, 0, 4, 4), .white)]
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Every answer makes pictures, and keeps what its makings kept, but the one that is absent`() async throws {
            let expected: Picture = [Tests.fill(Tests.rectangle(0, 0, 4, 4), .white)]
            for (drawing, times) in [(Picture.Drawing.cpu, 1), (Picture.Drawing(Picture.Renderer.cpu), 1), (.absent, 2)] {
                let count = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
                #expect(try await drawing.make(Self.marked(count)) == expected)
                #expect(try await drawing.make(Self.marked(count)) == expected)
                #expect(count.value == times)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Drawing through a renderer gives its frames in either form, and a launch chooses it as any other`() async throws {
            let picture: Picture = [Tests.fill(Tests.rectangle(0, 0, 3, 3), Tests.translucent)]
            var plain = Tests.canvas(6, 6)
            try Picture.Renderer.cpu.render(picture, into: &plain)
            try await withDependencies {
                $0.drawing = Picture.Drawing(Picture.Renderer.cpu)
            } operation: {
                @Dependency(\.drawing) var drawing
                let working = try await drawing.draw(picture, width: 6, height: 6, over: .transparent, as: .working)
                #expect(working == .init(pixels: .working(plain)))
                let encoded = try await drawing.draw(picture, width: 6, height: 6, over: .transparent, as: .encoded)
                #expect(encoded == .init(pixels: .encoded(plain.map { Pixel::Pixel.BGRA($0) })))
            }
        }
    }

    extension `Picture CPU Tests`.`Drawing answered in pure Swift gives the frames the renderer draws, and keeps the images it drew` {
        final class Gate: Sendable {
            let entered = Atomic(false)
            let opened = Atomic(false)
        }

        struct Held: Picture.Image.Drawing {
            let gate: Gate

            static func == (first: Self, second: Self) -> Bool { first.gate === second.gate }

            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(gate)) }

            func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
                gate.entered.store(true, ordering: .sequentiallyConsistent)
                let clock = ContinuousClock()
                let end = clock.now.advanced(by: .seconds(20))
                while !gate.opened.load(ordering: .sequentiallyConsistent), clock.now < end {}
                return Raster(width: 4, height: 4, repeating: Picture.Color.white.pixel)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A frame asked for while another draws its images waits for its turn`() async throws {
            let gate = Gate()
            let owner = Picture.Renderer.CPU.Owner(bound: 1 << 16)
            let held: Picture = [.fill(Tests.rectangle(0, 0, 4, 4), .image(.init(Held(gate: gate), placement: Picture.Transform.identity)))]
            let first = Task { try await owner.frame(held, width: 4, height: 4, over: .transparent, as: .working) }
            while !gate.entered.load(ordering: .sequentiallyConsistent) { await Task.yield() }
            let second = Task { try await owner.frame([Tests.fill(Tests.rectangle(0, 0, 4, 4), Tests.red)], width: 4, height: 4, over: .transparent, as: .working) }
            while await owner.waiting.isEmpty { await Task.yield() }
            gate.opened.store(true, ordering: .sequentiallyConsistent)
            #expect(try await first.value.pixels == .working(Tests.canvas(4, 4, Picture.Color.white.pixel)))
            #expect(try await second.value.pixels == .working(Tests.canvas(4, 4, Tests.red.pixel)))
            #expect(await owner.waiting.isEmpty)
        }
    }
#endif
