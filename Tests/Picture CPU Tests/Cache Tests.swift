import Standard_Library_Extensions_Test_Support
import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A cache keeps what fits it, under what it was drawn from` {}
}

#if CPU
    import Picture
    import Picture_Drawing
    import Synchronization

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`A cache keeps what fits it, under what it was drawn from` {
        typealias Tests = `Picture CPU Tests`
        typealias Cache = Picture.Renderer.CPU.Cache

        static func drawing(_ image: Picture.Image) throws -> Cache.Key {
            guard case .drawing(let source) = image.content else { throw Picture.Renderer.Error.unsupported }
            return Cache.Key(source)
        }

        static let part = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 6, ury: 5)

        @Test
        func `A raster as large as the bound is kept, a larger one is not, and its hash is that of its pixels`() throws {
            let inner = Picture.Image([Tests.fill(Tests.rectangle(0, 0, 6, 5), Tests.red)], in: Self.part, scale: 1)
            let key = try Self.drawing(inner)
            for (bound, held) in [(29, false), (30, true)] {
                var cache = Cache(bound: bound)
                let raster = Tests.canvas(6, 5, Tests.red.pixel)
                let kept = cache.keep(raster, for: key)
                var hasher = Hasher()
                hasher.combine(raster)
                #expect(kept.hash == hasher.finalize())
                #expect(kept.hash != cache.keep(Tests.canvas(6, 5, Tests.blue.pixel), for: key).hash)
                #expect(cache.holds(key) == held, "\(bound)")
            }
        }

        @Test
        func `The sources of a picture are each named once, with those they hold, and ready once those are kept`() throws {
            let inner = Picture.Image([Tests.fill(Tests.rectangle(0, 0, 6, 5), Tests.red)], in: Self.part, scale: 1)
            let holder: Picture = [.shape(.init(Tests.rectangle(0, 0, 6, 5), fill: .init(.image(inner))))]
            let outer = Picture.Image(holder, in: Self.part, scale: 2)
            let shape = Picture.Element.shape(.init(Tests.rectangle(0, 0, 6, 5), fill: .init(.image(outer))))
            let (small, large) = (try Self.drawing(inner), try Self.drawing(outer))
            var named: Set<Cache.Key> = []
            Cache.sources(of: [shape, shape], under: .dark, into: &named)
            #expect(named == [small, large])
            var again: Set<Cache.Key> = [large]
            Cache.sources(of: [shape], under: .dark, into: &again)
            #expect(again == [large])
            var cache = Cache(bound: 1024)
            #expect(cache.ready(among: named) == [small])
            cache.keep(Tests.canvas(6, 5), for: small)
            #expect(cache.ready(among: named) == [small, large])
        }

        #if Drawing
            @Test(.hang)
            func `A picture that fits is kept though one it holds does not`() async throws {
                let supply = Tests.`A drawing's own failure reaches whoever drew it unchanged, and nothing is kept for it`.Supply()
                supply.state.withLock { $0.failing = false }
                let picture: Picture = [
                    .image(
                        Tests.`A drawing's own failure reaches whoever drew it unchanged, and nothing is kept for it`.scene(supply),
                        in: Tests.`A drawing's own failure reaches whoever drew it unchanged, and nothing is kept for it`.rectangle,
                        scale: 0.25
                    )
                ]
                let drawing = Picture.Drawing.cpu(keeping: 20)
                var counts: [Int] = []
                for _ in 0..<3 {
                    _ = try await drawing.draw(picture, width: 12, height: 10, over: .transparent, as: .working)
                    counts.append(supply.count)
                }
                #expect(counts == [4, 5, 6])
            }

            @Test(.hang)
            func `Each frame that waits is let on by the one before it`() async throws {
                let owner = Picture.Renderer.CPU.Owner(bound: 1 << 16)
                let frames = try await owner.lined([Tests.fill(Tests.rectangle(0, 0, 4, 4), Tests.red)])
                #expect(frames == [Picture.Drawing.Frame](repeating: .init(pixels: .working(Tests.canvas(4, 4, Tests.red.pixel))), count: 3))
            }
        #endif
    }

    #if Drawing
        extension Picture.Renderer.CPU.Owner {
            func lined(_ picture: Picture) async throws -> [Picture.Drawing.Frame] {
                turns.next += 1
                let asked = (0..<3).map { _ in
                    Task.immediate { try await self.frame(picture, width: 4, height: 4, over: .transparent, as: .working) }
                }
                #expect(waiting.count == 3)
                turns.serving += 1
                waiting.removeValue(forKey: turns.serving)?.resume()
                var frames: [Picture.Drawing.Frame] = []
                for asking in asked { frames.append(try await asking.value) }
                return frames
            }
        }
    #endif
#endif
