import Testing

@testable import Picture_Store

#if FileCache
    import File_Cache
    import Picture_CPU

    @Suite struct `Store Tests` {
        static func square(_ x: Double, _ size: Double, _ color: Picture.Color) -> Picture.Element {
            let corners: [Picture.Plane.Point<2>] = [.init([x, 1]), .init([x + size, 1]), .init([x + size, 1 + size]), .init([x, 1 + size])]
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
            return .shape(Picture.Shape(path, fill: .init(.solid(color))))
        }

        static let picture: Picture = [square(2.5, 7.25, .black), square(9, 3, .white)]

        static let cache = File.Cache(File.Directory(File.Path("/tmp/picture-store-tests")))

        static func key(_ store: Picture.Store, _ picture: Picture = picture, form: Swift.String = "raw") throws -> File.Cache.Key {
            try #require(store.key(picture, width: 24, height: 16, over: .transparent, form: form))
        }

        @Test func `a changed picture, size, ground, form or edition is another key`() throws {
            let store = Picture.Store(Self.cache, edition: "one")
            let other = Picture.Store(Self.cache, edition: "two")
            let moved: Picture = [Self.square(2.5, 7.25, .black), Self.square(9.0001, 3, .white)]
            let keys = [
                store.key(Self.picture, width: 24, height: 16, over: .transparent, form: "raw"),
                store.key(moved, width: 24, height: 16, over: .transparent, form: "raw"),
                store.key(Self.picture, width: 16, height: 24, over: .transparent, form: "raw"),
                store.key(Self.picture, width: 24, height: 16, over: Picture.Color.white.pixel, form: "raw"),
                store.key(Self.picture, width: 24, height: 16, over: .transparent, form: "png"),
                other.key(Self.picture, width: 24, height: 16, over: .transparent, form: "raw"),
            ]
            #expect(Set(keys.compactMap { $0 }).count == keys.count)
            #expect(Picture.Store.cpu(Self.cache).key(Self.picture, width: 24, height: 16, over: .transparent, form: "raw") != keys[0])
            #expect(keys[0] == store.key(Self.picture, width: 24, height: 16, over: .transparent, form: "raw"))
        }

        @Test func `a picture's key is of its value alone: shared and copied equal arrays give one key, one changed element another`() throws {
            let store = Picture.Store(Self.cache, edition: "one")
            func key(_ picture: Picture) -> File.Cache.Key? {
                store.key(picture, width: 24, height: 16, over: .transparent, form: "raw")
            }
            let swarm = Picture.Sprites(
                (0..<40).map { index in
                    Picture.Sprites.Sprite(center: .init([Double(index), 3]), radius: 2, color: .init(red: 1, green: Float(index) / 40, blue: 0))
                }
            )
            let copied = Picture.Sprites(swarm.sprites.map { $0 }, profile: swarm.profile)
            let shared: Picture = [.sprites(swarm), .sprites(swarm)]
            let fresh: Picture = [.sprites(swarm), .sprites(copied)]
            #expect(key(shared) != nil)
            #expect(key(shared) == key(fresh))
            let inner = Picture((0..<12).map { Self.square(Double($0), 1.5, .white) })
            let again = Picture(inner.elements.map { $0 })
            let groups: Picture = [.group(.init(inner)), .group(.init(inner))]
            let copies: Picture = [.group(.init(inner)), .group(.init(again))]
            #expect(key(groups) != nil)
            #expect(key(groups) == key(copies))
            var changed = swarm.sprites
            changed[39].radius = 2.5
            #expect(key(shared) != key([.sprites(swarm), .sprites(Picture.Sprites(changed, profile: swarm.profile))]))
            let other = Picture((0..<12).map { Self.square(Double($0), $0 == 11 ? 1.25 : 1.5, .white) })
            #expect(key(groups) != key([.group(.init(inner)), .group(.init(other))]))
        }

        @Test func `a picture with a kept image has the same key in every process`() throws {
            let inner: Picture = [Self.square(1, 3, .white)]
            let rectangle = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 8)
            let image = Picture.Image(inner, in: rectangle, scale: 2)
            let picture: Picture = [.fill(Picture.Plane.Path(subpaths: []), .image(image))]
            let store = Picture.Store(Self.cache, edition: "fixed")
            let hex = try Self.key(store, picture).hex
            #expect(hex == "1579e05af4f5549d39e9082b325e18a92646c716597d8596a38afd7725b90fbb")
        }

        struct Unwritten: Picture.Image.Drawing {
            func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> { throw .unsupported }
        }

        @Test func `a picture that has no byte form has no key`() {
            let picture: Picture = [.fill(Picture.Plane.Path(subpaths: []), .image(Picture.Image(Unwritten(), placement: Matrix<3, 3, Double>.identity)))]
            #expect(Picture.Store(Self.cache, edition: "one").key(picture, width: 1, height: 1, over: .transparent, form: "raw") == nil)
        }
    }
#endif
