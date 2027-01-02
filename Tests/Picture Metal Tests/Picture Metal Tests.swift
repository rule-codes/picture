import Standard_Library_Extensions_Test_Support
import Testing

@Suite
struct `Metal Tests` {}

#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Drawing
    @testable import Picture_Metal
    import Picture_Test_Support
    import Numeric
    import Synchronization
    import Metal

    extension `Metal Tests` {
        final class Reports: Sendable {
            struct State {
                var all: [Picture.Renderer.Metal.Fallback] = []
            }

            // SAFETY: a Mutex, not an actor: these fields change together in one step with no await inside; no atomic holds them.
            let state = Mutex(State())

            var all: [Picture.Renderer.Metal.Fallback] { state.withLock { $0.all } }

            func add(_ fallback: Picture.Renderer.Metal.Fallback) {
                state.withLock { $0.all.append(fallback) }
            }
        }

        static func at(_ x: Double, _ y: Double) -> Picture.Plane.Point<2> { Picture.Sample.at(x, y) }

        static func polygon(_ corners: [Picture.Plane.Point<2>]) -> Picture.Plane.Path { Picture.Sample.polygon(corners) }

        static func rectangle(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Picture.Plane.Path {
            Picture.Sample.rectangle(x, y, width, height)
        }

        static func fill(_ path: Picture.Plane.Path, _ color: Picture.Color, rule: Direction::Direction.Winding.Rule = .nonzero) -> Picture.Element {
            Picture.Sample.fill(path, color, rule: rule)
        }

        static var triangle: Picture.Plane.Path { Picture.Sample.triangle }
        static var red: Picture.Color { Picture.Sample.red }
        static var blue: Picture.Color { Picture.Sample.blue }
        static var cream: Picture.Color { Picture.Sample.cream }
        static var backdrop: [Picture.Element] { Picture.Sample.backdrop }
        static var content: Picture { Picture.Sample.content }

        static func drawn(_ picture: Picture) throws -> (cpu: Raster<Picture.Pixel>, metal: Raster<Picture.Pixel>, fallbacks: [Picture.Renderer.Metal.Fallback])? {
            let reports = Reports()
            guard let metal = Picture.Renderer.metal(fallback: { reports.add($0) }) else { return nil }
            var expected = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: cream.pixel)
            var actual = expected
            try Picture.Renderer.cpu.render(picture, into: &expected)
            try metal.render(picture, into: &actual)
            return (expected, actual, reports.all)
        }

        static func distance(_ a: Raster<Picture.Pixel>, _ b: Raster<Picture.Pixel>) -> Float { Picture.Sample.distance(a, b) }

        static func agree(_ a: Raster<Picture.Pixel>, _ b: Raster<Picture.Pixel>) -> (agree: Bool, worst: Int, beyond: Int) {
            Picture.Sample.agree(a, b)
        }

        static var ported: [(name: String, picture: Picture, tolerance: Float)] { Picture.Sample.ported }

        @Test
        func `The GPU draws every ported feature itself, within its tolerance of the CPU`() throws {
            for (name, picture, tolerance) in Self.ported {
                guard let drawn = try Self.drawn(picture) else { return }
                #expect(drawn.fallbacks.isEmpty, "\(name) fell back: \(drawn.fallbacks)")
                let distance = Self.distance(drawn.cpu, drawn.metal)
                let agreement = Self.agree(drawn.cpu, drawn.metal)
                #expect(agreement.agree || distance <= tolerance, "\(name): \(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one; differs by \(distance)")
            }
        }

        static var strokes: [(name: String, picture: Picture)] { Picture.Sample.strokes }

        @Test
        func
            `The GPU strokes as the union of pieces, which differs from the CPU's outline by more than a hundredth in at most one pixel in 25, by more than a tenth in one in 200, and never by a quarter`()
            throws
        {
            for (name, picture) in Self.strokes {
                guard let drawn = try Self.drawn(picture) else { return }
                #expect(drawn.fallbacks.isEmpty, "\(name) fell back: \(drawn.fallbacks)")
                let differing = zip(drawn.cpu.pixels, drawn.metal.pixels).filter { p, q in
                    Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha)) > 1e-2
                }
                #expect(differing.count * 25 <= drawn.cpu.pixels.count, "\(name): \(differing.count) pixels differ")
                let far = zip(drawn.cpu.pixels, drawn.metal.pixels).filter { p, q in
                    Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha)) > 0.1
                }
                #expect(far.count * 200 <= drawn.cpu.pixels.count, "\(name): \(far.count) pixels differ by more than a tenth")
                let distance = Self.distance(drawn.cpu, drawn.metal)
                #expect(distance <= 0.25, "\(name) differs by \(distance)")
            }
        }

        @Test
        func `A dot, a subpath of no length under a round cap, is drawn by the GPU as a disc near the CPU's`() throws {
            let dots = Picture.Plane.Path(subpaths: [
                .init(start: Self.at(12, 14), segments: [], isClosed: false),
                .init(start: Self.at(26, 22), segments: [.line(.init(start: Self.at(26, 22), end: Self.at(26, 22)))], isClosed: false),
            ])
            let picture = Picture(Self.backdrop + [.stroke(dots, .solid(Self.blue), pen: Picture.Plane.Path.Stroke(width: 7, join: .round, cap: .round))])
            guard let drawn = try Self.drawn(picture) else { return }
            #expect(drawn.fallbacks.isEmpty)
            let far = zip(drawn.cpu.pixels, drawn.metal.pixels).filter { p, q in
                Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha)) > 0.1
            }
            #expect(far.count * 200 <= drawn.cpu.pixels.count, "\(far.count) pixels differ by more than a tenth")
            #expect(Self.distance(drawn.cpu, drawn.metal) <= 0.25)
        }

        @Test
        func `The kernels compile on every machine, a virtual one too, and one without Metal fails here`() throws {
            let device = try #require(MTLCreateSystemDefaultDevice(), "no Metal device, so nothing here compiled the kernels")
            let options = MTLCompileOptions()
            options.mathMode = .relaxed
            let library = try device.makeLibrary(source: `Generated kernels`.text, options: options)
            #expect(Set(Picture.Renderer.Metal.Device.names).isSubset(of: library.functionNames), "\(device.name)")
        }

        @Test
        func `Where there is a physical GPU there is a renderer, so no test here passes by finding none`() {
            guard let device = MTLCreateSystemDefaultDevice(), !device.name.contains("Paravirtual") else { return }
            #expect(Picture.Renderer.metal != nil, "\(device.name)")
        }

        @Test
        func `Pixels encoded on the GPU are those the CPU encodes from the GPU's drawing`() throws {
            guard let metal = Picture.Renderer.metal else { return }
            for (name, picture, _) in Self.ported {
                let ground = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: Picture.Color(red: 0.2, green: 0.4, blue: 0.9, alpha: 0.6).pixel)
                var drawn = ground
                try metal.render(picture, into: &drawn)
                let expected = drawn.map { Pixel::Pixel.BGRA($0) }
                let encoded = try metal.encoded(picture, over: ground)
                #expect(encoded == expected, "\(name)")
            }
        }

        @Test
        func `Grain on the GPU matches the CPU's within a level but for a few pixels whose cell edge lies within rounding, by at most two shares`() throws {
            let grain = Picture.Effect.Grain(seed: .init(3, 4), amount: 0.3, size: 1.5)
            let turned = Picture.Transform(rows: [[0.93, 0.21, 3.7], [-0.21, 0.93, 5.3]])
            let picture = Picture(Self.backdrop + [.group(.init([.layer(Picture.Layer(Self.content, effects: [.grain(grain)]))], transform: turned))])
            guard let drawn = try Self.drawn(picture) else { return }
            #expect(drawn.fallbacks.isEmpty)
            let agreement = Self.agree(drawn.cpu, drawn.metal)
            #expect(agreement.beyond * 500 <= drawn.cpu.pixels.count, "\(agreement.beyond) pixels more than one level apart")
            #expect(Self.distance(drawn.cpu, drawn.metal) <= 2 * Float(grain.amount))
        }

        @Test
        func `Grains one after another, applied by the GPU in one pass, match the CPU's applied in turn`() throws {
            let first = Picture.Effect.Grain(seed: .init(5, 6), amount: 0.2, size: 2.5)
            let second = Picture.Effect.Grain(seed: .init(7, 8), amount: 0.14, size: 8)
            let picture = Picture(Self.backdrop + [.layer(Picture.Layer(Self.content, effects: [.grain(first), .grain(second), .blur(.init(deviation: 1))]))])
            guard let drawn = try Self.drawn(picture) else { return }
            #expect(drawn.fallbacks.isEmpty)
            let agreement = Self.agree(drawn.cpu, drawn.metal)
            #expect(agreement.beyond * 500 <= drawn.cpu.pixels.count, "\(agreement.beyond) pixels more than one level apart")
        }

        @Test
        func `An effect the GPU lacks falls back to the CPU on the same pixels, and says so`() throws {
            let picture = Picture(Self.backdrop + [.layer(Picture.Layer(Self.content, effects: [.pixelation(.init(width: 3, height: 4)), .blur(.init(deviation: 2))]))])
            guard let drawn = try Self.drawn(picture) else { return }
            #expect(drawn.fallbacks == [.pixelation])
            let agreement = Self.agree(drawn.cpu, drawn.metal)
            #expect(agreement.agree, "\(agreement.worst) levels apart, \(agreement.beyond) beyond one")
        }

        @Test(.hang)
        func `A renderer drawing a picture again puts its layers down from their kept sheets, as a fresh renderer draws them`() async throws {
            guard let kept = Picture.Renderer.Metal.Owner() else { return }
            for (name, picture, _) in Self.ported {
                guard let fresh = Picture.Renderer.metal(fallback: { _ in }) else { return }
                var plain = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel)
                try fresh.render(picture, into: &plain)
                for _ in 0..<3 {
                    let again = try await kept.rendered(picture, over: Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel))
                    #expect(again.pixels == plain.pixels, "\(name)")
                }
            }
        }

        @Test(.hang)
        func `A renderer drawing pictures one after another, its outlines kept between them, draws each as a fresh renderer does`() async throws {
            guard let kept = Picture.Renderer.Metal.Owner() else { return }
            let shapes = Self.backdrop + Self.content.elements
            let pictures: [Picture] = [Picture(shapes)] + Self.strokes.map { Picture(shapes + $0.picture.elements) } + [Picture(shapes)]
            for picture in pictures + pictures.reversed() {
                guard let fresh = Picture.Renderer.metal(fallback: { _ in }) else { return }
                var plain = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel)
                let again = try await kept.rendered(picture, over: plain)
                try fresh.render(picture, into: &plain)
                #expect(again.pixels == plain.pixels)
            }
        }

        @Test(.hang)
        func `Pictures sent to one renderer all at once, sharing layers and parts, are each drawn as a fresh renderer draws it`() async throws {
            guard let kept = Picture.Renderer.Metal.Owner() else { return }
            let pictures = (Self.ported.map(\.picture) + Self.shown.map(\.picture)) + (Self.ported.map(\.picture) + Self.shown.map(\.picture))
            var plain: [Raster<Picture.Pixel>] = []
            for picture in pictures {
                guard let fresh = Picture.Renderer.metal(fallback: { _ in }) else { return }
                var raster = try Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel)
                try fresh.render(picture, into: &raster)
                plain.append(raster)
            }
            let drawn = try await withThrowingTaskGroup(of: (Int, Raster<Picture.Pixel>).self) { group in
                for (index, picture) in pictures.enumerated() {
                    group.addTask {
                        let raster = try await kept.rendered(picture, over: Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel))
                        return (index, raster)
                    }
                }
                var drawn: [Int: Raster<Picture.Pixel>] = [:]
                for try await (index, raster) in group { drawn[index] = raster }
                return drawn
            }
            for index in pictures.indices {
                #expect(drawn[index]?.pixels == plain[index].pixels, "picture \(index)")
            }
        }
    }
#endif
