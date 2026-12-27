import Testing

extension `Metal Tests` {
    @Suite
    struct `Drawing answered on the GPU gives the frames a fresh Metal renderer draws, and keeps what it shares between them` {}
}

#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Picture_Metal

    extension `Metal Tests`.`Drawing answered on the GPU gives the frames a fresh Metal renderer draws, and keeps what it shares between them` {
        typealias Tests = `Metal Tests`

        static func fresh(_ picture: Picture) throws -> Raster<Picture.Pixel>? {
            guard let renderer = Picture.Renderer.metal(fallback: { _ in }) else { return nil }
            var raster = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: Tests.cream.pixel)
            try renderer.render(picture, into: &raster)
            return raster
        }

        @Test(.timeLimit(.minutes(1)))
        func `A frame asked for as working pixels holds the pixels a fresh renderer draws, picture after picture`() async throws {
            guard let drawing = Picture.Drawing.metal() else { return }
            for _ in 0..<2 {
                for (name, picture, _) in Tests.ported {
                    guard let plain = try Self.fresh(picture) else { return }
                    let frame = try await drawing.draw(picture, width: 40, height: 40, over: Tests.cream.pixel, as: .working)
                    #expect(frame.pixels == .working(plain), "\(name)")
                    #expect(frame.left.isEmpty, "\(name)")
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A frame asked for as encoded pixels holds the working pixels' encoding`() async throws {
            guard let drawing = Picture.Drawing.metal() else { return }
            for (name, picture, _) in Tests.ported {
                guard let plain = try Self.fresh(picture) else { return }
                let frame = try await drawing.draw(picture, width: 40, height: 40, over: Tests.cream.pixel, as: .encoded)
                #expect(frame.pixels == .encoded(plain.map { Pixel::Pixel.BGRA($0) }), "\(name)")
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Frames asked for all at once are each the frame asked for alone, however their turns fall`() async throws {
            guard let drawing = Picture.Drawing.metal() else { return }
            let pictures = (0..<3).flatMap { _ in Tests.ported.map(\.1) }
            var alone: [Raster<Picture.Pixel>] = []
            for picture in pictures {
                guard let plain = try Self.fresh(picture) else { return }
                alone.append(plain)
            }
            let drawn = try await withThrowingTaskGroup(of: (Int, Picture.Drawing.Frame).self) { group in
                for (index, picture) in pictures.enumerated() {
                    group.addTask { (index, try await drawing.draw(picture, width: 40, height: 40, over: Tests.cream.pixel, as: .working)) }
                }
                var drawn = [Picture.Drawing.Frame?](repeating: nil, count: pictures.count)
                for try await (index, frame) in group { drawn[index] = frame }
                return drawn
            }
            for (index, frame) in drawn.enumerated() {
                #expect(frame?.pixels == .working(alone[index]), "picture \(index)")
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A part left to the renderer in pure Swift is named in its frame`() async throws {
            guard let drawing = Picture.Drawing.metal() else { return }
            let picture: Picture = [.layer(Picture.Layer(Tests.content, effects: [.pixelation(.init(width: 3, height: 4))]))]
            let frame = try await drawing.draw(picture, width: 40, height: 40, over: Tests.cream.pixel, as: .working)
            #expect(frame.left == [.pixelation])
        }

        @Test(.timeLimit(.minutes(1)))
        func `A frame of no size is refused`() async {
            guard let drawing = Picture.Drawing.metal() else { return }
            await #expect(throws: Picture.Renderer.Error.self) {
                try await drawing.draw(Tests.content, width: .zero, height: 40, over: Tests.cream.pixel, as: .working)
            }
        }
    }
#endif
