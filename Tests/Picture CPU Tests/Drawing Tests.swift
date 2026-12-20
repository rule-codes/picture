import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `Drawing answered in pure Swift gives the frames the renderer draws, and keeps the images it drew` {}
}

#if CPU && Drawing
    import Dependency
    import Picture
    import Picture_CPU
    import Picture_Drawing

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
#endif
