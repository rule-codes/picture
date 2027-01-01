import Standard_Library_Extensions_Test_Support
import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A drawing's own failure reaches whoever drew it unchanged, and nothing is kept for it` {}
}

#if CPU
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Synchronization

    extension `Picture CPU Tests`.`A drawing's own failure reaches whoever drew it unchanged, and nothing is kept for it` {
        typealias Tests = `Picture CPU Tests`

        enum Missing: Swift.Error, Hashable {
            case gone(Int)
            case late
        }

        final class Supply: Sendable {
            struct State {
                var failing = true
                var asked = 0
            }

            // SAFETY: a Mutex, not an actor: these fields change together in one step with no await inside; no atomic holds them.
            let state = Mutex(State())

            var count: Int { state.withLock { $0.asked } }
        }

        struct Supplied: Picture.Image.Drawing {
            let level: Float
            let supply: Supply

            static func == (first: Self, second: Self) -> Bool { first.level == second.level }

            func hash(into hasher: inout Hasher) { hasher.combine(level) }

            func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
                let failing = supply.state.withLock { state in
                    state.asked += 1
                    return state.failing
                }
                if failing { throw .drawing(.init(Missing.gone(7))) }
                return try Raster(width: 6, height: 5, over: Picture.Color(red: level, green: level, blue: level).pixel)
            }
        }

        static let failure = Picture.Renderer.Error.drawing(.init(Missing.gone(7)))

        static let rectangle = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 12, ury: 10)

        static func scene(_ supply: Supply) -> Picture {
            let image = Picture.Image(Supplied(level: 0.7, supply: supply), placement: .init(rows: [[1, 0, 3], [0, 1, 2]]))
            return [
                Tests.fill(Tests.rectangle(0, 0, 12, 10), Picture.Color(gray: 0.2)),
                .group(.init([.layer(.init([.fill(Tests.rectangle(3, 2, 6, 5), .image(image))], opacity: 0.9))])),
            ]
        }

        static func pictures(_ supply: Supply) -> [String: Picture] {
            ["scene": scene(supply), "kept": [.image(scene(supply), in: rectangle, scale: 2, samples: 2)]]
        }

        @Test
        func `A drawing that two kept pictures hold is asked for once in a frame`() throws {
            let supply = Supply()
            supply.state.withLock { $0.failing = false }
            func kept(_ opacity: Float) -> Picture.Element {
                let held = Picture([.layer(.init(Self.scene(supply), opacity: opacity))])
                return .fill(Tests.rectangle(0, 0, 12, 10), .image(.init(held, in: Self.rectangle, scale: 1)))
            }
            _ = try Tests.drawn([kept(0.5), kept(0.25)], on: Tests.canvas(12, 10))
            #expect(supply.count == 1)
        }

        #if Drawing
            @Test(.hang, arguments: [Cardinal.zero, 1_048_576])
            func `A frame whose drawing fails throws that failure, and the next is drawn`(keeping: Cardinal) async throws {
                let supply = Supply()
                for (name, picture) in Self.pictures(supply) {
                    let drawing = Picture.Drawing.cpu(keeping: keeping)
                    supply.state.withLock { $0.failing = true }
                    await #expect(throws: Self.failure, "\(name)") {
                        try await drawing.draw(picture, width: 12, height: 10, over: .transparent, as: .working)
                    }
                    supply.state.withLock { $0.failing = false }
                    let frame = try await drawing.draw(picture, width: 12, height: 10, over: .transparent, as: .working)
                    #expect(frame.pixels == .working(try Tests.drawn(picture, on: Tests.canvas(12, 10))), "\(name)")
                }
            }
        #endif

        @Test
        func `A failure is its error with its type: equal exactly when the errors are, hashed and described as they are`() {
            let failure = Picture.Image.Failure(Missing.gone(7))
            #expect(failure == Picture.Image.Failure(Missing.gone(7)))
            #expect(failure.hashValue == Picture.Image.Failure(Missing.gone(7)).hashValue)
            #expect(failure != Picture.Image.Failure(Missing.gone(8)))
            #expect(failure != Picture.Image.Failure(Missing.late))
            #expect(failure != Picture.Image.Failure(Picture.Renderer.Error.unsupported))
            #expect(failure.error(as: Missing.self) == .gone(7))
            #expect(failure.error(as: Picture.Renderer.Error.self) == nil)
            #expect(failure.description == String(describing: Missing.gone(7)))
            #expect(Picture.Renderer.Error.drawing(failure) != .unsupported)
        }

        @Test
        func `The failure comes back unchanged from the drawing, its source and its image drawn alone`() {
            let supply = Supply()
            let drawing = Supplied(level: 0.7, supply: supply)
            #expect(throws: Self.failure) { try drawing.raster(through: Tests.renderer) }
            #expect(throws: Self.failure) { try Picture.Image.Source(drawing).raster(through: Tests.renderer) }
            #expect(throws: Self.failure) { try Picture.Image(drawing, placement: Picture.Transform.identity).drawn(through: Tests.renderer) }
            #expect(throws: Self.failure) {
                try Picture.Image(Self.scene(supply), in: Self.rectangle, scale: 2, through: Tests.renderer)
            }
        }

        @Test
        func `A renderer drawing a picture that shows the drawing fails with it unchanged and leaves the raster as it was`() {
            for (name, picture) in Self.pictures(Supply()) {
                let renderer = Picture.Renderer.cpu
                var raster = Tests.canvas(12, 10, Tests.pixel(0.1, 0.2, 0.3, 1))
                #expect(throws: Self.failure, "\(name)") { try renderer.render(picture, into: &raster) }
                #expect(raster == Tests.canvas(12, 10, Tests.pixel(0.1, 0.2, 0.3, 1)), "\(name)")
            }
        }

        @Test
        func `Nothing is kept for a drawing that failed: an equal drawing asked for later is drawn, and shown`() throws {
            for name in Self.pictures(Supply()).keys.sorted() {
                let supply = Supply()
                let picture = Self.pictures(supply)[name] ?? .empty
                let renderer = Picture.Renderer.cpu
                var raster = Tests.canvas(12, 10)
                #expect(throws: Self.failure, "\(name)") { try renderer.render(picture, into: &raster) }
                supply.state.withLock { $0 = Supply.State(failing: false) }
                let later = Self.pictures(supply)[name] ?? .empty
                try renderer.render(later, into: &raster)
                #expect(supply.count == 1, "\(name)")
                var fresh = Tests.canvas(12, 10)
                try Picture.Renderer.cpu.render(later, into: &fresh)
                #expect(raster == fresh, "\(name)")
                #expect(raster != Tests.canvas(12, 10), "\(name)")
            }
        }
    }
#endif
