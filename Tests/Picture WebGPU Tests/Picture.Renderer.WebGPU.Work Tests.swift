#if WebGPU && DEBUG
    import Picture
    import Picture_CPU
    import Picture_Sample
    import Testing

    @testable import Picture_WebGPU

    @Suite
    struct `Picture.Renderer.WebGPU.Work Tests` {
        typealias Whole = `Picture.Renderer.WebGPU.Context Tests`

        static func digest(_ work: [Picture.Renderer.WebGPU.Work]) -> Swift.String {
            var digest: UInt64 = 0xCBF2_9CE4_8422_2325
            for byte in "\(work)".utf8 { digest = (digest ^ UInt64(byte)) &* 0x100_0000_01B3 }
            return Swift.String(digest, radix: 16)
        }

        static func given(_ picture: Picture) throws -> [Picture.Renderer.WebGPU.Work] {
            var context = try Whole.context()
            context.work = []
            let side = Whole.side
            let failure = Whole.failure(&context) { context throws(Picture.Renderer.Error) in
                try context.present(picture, width: side, height: side, over: Picture.Sample.cream.pixel)
                try context.render(picture, width: side, height: side, over: .transparent) { _ in }
                try context.encode(picture, width: side, height: side, over: Picture.Sample.cream.pixel) { _ in }
                try context.draw(picture, width: 30, height: side, over: .transparent)
            }
            #expect(failure == nil)
            let covering = Whole.failure(&context) { context throws(Picture.Renderer.Error) in try context.covering(picture, width: 40, height: 40) { _ in } }
            #expect(covering == nil || covering == .unsupported)
            return context.work ?? []
        }

        @Test
        func `Each picture hands the GPU the work whose pixels the fixture found right`() throws {
            for (name, picture) in Whole.pictures + Picture.Sample.combined {
                let digest = Self.digest(try Self.given(picture))
                #expect(Self.right[name] == digest, "\(name): run Picture WebGPU Fixture in a browser, and take the new digest over only where it passes")
            }
            #expect(Self.right.count == Whole.pictures.count + Picture.Sample.combined.count)
        }

        @Test
        func `Values are written as words of four bytes, the last filled up with zeros`() {
            #expect(Picture.Renderer.WebGPU.Work.words([UInt16(1), 2, 3]) == [0x2_0001, 3])
            #expect(Picture.Renderer.WebGPU.Work.words([Float(1), -2]) == [0x3F80_0000, 0xC000_0000])
            #expect(Picture.Renderer.WebGPU.Work.words([UInt8]()).isEmpty)
        }

        @Test
        func `Pixels are encoded from their texture, or from the heap where they have none`() throws {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: 8, bottom: 4)
            for (settled, kernel, columns, rows) in [(false, "encoding", 8, 4), (true, "encode", 32, 1)] {
                var context = try Whole.context()
                let canvas = try context.blank(box)
                if settled { try context.settle(canvas) }
                context.work = []
                let target = try context.encoded(canvas)
                let last = try #require(context.work?.last)
                guard case .dispatch(kernel, columns: columns, rows: rows, let bases, let textures) = last else {
                    Issue.record("\(last)")
                    continue
                }
                #expect(textures == (settled ? [] : [SIMD2(8, 4)]))
                let words: [UInt32] = settled ? [32] : [8, 4]
                let values = try #require(bases.last)
                #expect(context.work?.contains(.write(at: values, words: words)) == true)
                #expect(Array(bases.dropLast()) == (settled ? [canvas.place, target, context.levels] : [target, context.levels]))
            }
        }

        static func parts(_ work: [Picture.Renderer.WebGPU.Work]) -> [Swift.String] {
            work.compactMap {
                switch $0 {
                case .reset, .write, .dispatch: nil
                case .begin(let size, _): size.map { "begin \($0.x) \($0.y)" } ?? "begin the page"
                case .draw(let name, _, _, _, _, _): name
                case .end: "end"
                case .submit: "submit"
                case .read: "read"
                case .release(let size): "release \(size.x) \(size.y)"
                }
            }
        }

        @Test
        func `Pages of another size take the place of the old ones, and shapes are laid on them again`() throws {
            var context = try Whole.context()
            let shape = Picture([Picture.Sample.fill(Picture.Sample.triangle, .white)])
            func parts(_ side: Cardinal) throws -> [Swift.String] {
                context.work = []
                try context.draw(shape, width: side, height: side, over: .transparent)
                return Self.parts(context.work ?? [])
            }
            #expect(try parts(40) == ["begin 40 40", "fragment_swept", "end", "begin 40 40", "fragment_brush", "end", "submit"])
            #expect(try parts(40) == ["begin 40 40", "fragment_brush", "end", "submit"])
            let larger = try parts(64)
            #expect(larger.prefix(4) == ["release 40 40", "begin 64 64", "fragment_swept", "end"])
            context.work = []
            try context.covering(shape, width: 40, height: 40) { _ in }
            #expect(Self.parts(context.work ?? []) == ["release 64 64", "begin 40 40", "fragment_swept", "end", "submit", "read"])
            #expect(try parts(40).contains("fragment_swept"))
            try context.covering(shape, width: 40, height: 40) { _ in }
            #expect(try parts(40).contains("fragment_swept"))
        }

        @Test
        func `A shape known at one size of the pages is laid again on pages of another`() throws {
            var context = try Whole.context()
            let clip = Picture.Clip(Picture.Sample.rectangle(4, 4, 30, 30))
            let clipped = Picture([.group(.init([Picture.Sample.fill(Picture.Sample.triangle, .white)], clip: clip))])
            for side: Cardinal in [40, 64] {
                context.work = []
                try context.draw(clipped, width: side, height: side, over: .transparent)
                #expect(context.known.count == 1)
                #expect(Self.parts(context.work ?? []).contains("fragment_swept"))
            }
        }

        @Test
        func `What is no longer drawn is let go`() throws {
            var context = try Whole.context(words: 65_536)
            let moving = Picture([.layer(Picture.Layer(Picture.Sample.content, effects: [.displacement(.init(seed: .init(1, 2), frequency: 0.2, amplitude: 2))]))])
            try context.draw(moving, width: 40, height: 40, over: .transparent)
            context.work = []
            for _ in 0..<2 { try context.draw(.empty, width: 40, height: 40, over: .transparent) }
            #expect(Self.parts(context.work ?? []).contains { $0.hasPrefix("release") })
            #expect(context.fields.isEmpty)
            let rectangle = Picture.Plane.Rectangle(llx: .quantized(0), lly: .quantized(0), urx: .quantized(40), ury: .quantized(40))
            var most = 0
            var released = 0
            for number in 0..<30 {
                let content = Picture([Picture.Sample.fill(Picture.Sample.rectangle(0, 0, 20, Double(number + 1)), .white)])
                context.work = []
                for _ in 0..<2 { try context.draw([.image(content, in: rectangle, scale: 1)], width: 20, height: 20, over: .transparent) }
                released += Self.parts(context.work ?? []).count { $0 == "release 40 40" }
                most = Swift.max(most, context.lasting.count)
                #expect(context.sheets.keys.allSatisfy { Int($0) >= context.mark })
            }
            #expect(released + context.lasting.count == 30)
            #expect(most < 30)
        }

        @Test
        func `Pixels carried through textures take the same work each time`() throws {
            var context = try Whole.context()
            let pixels = (0..<16).map { Picture.Pixel(color: .init(red: Float($0) / 16, green: 0.25, blue: 1), alpha: 1) }
            var works: [[Picture.Renderer.WebGPU.Work]] = []
            for _ in 0..<2 {
                context.work = []
                try context.carried(pixels, width: 4, height: 4, by: SIMD2(0.5, 0)) { _ in }
                works.append(context.work ?? [])
            }
            #expect(works[0] == works[1])
            #expect(works[0].contains { if case .write(_, let words) = $0 { words == [0x3F00_0000, 0, 0, 0] } else { false } })
            #expect(Self.parts(works[0]) == ["begin 4 4", "fragment_shown", "end", "release 4 4", "release 4 4", "submit", "read"])
            #expect(Self.digest(works[0]) == "273da01929e07eee")
        }

        static let right: [Swift.String: Swift.String] = [
            "a part drawn finer than it is shown": "613befbca15c3b6d",
            "a part within a part": "d8d37fc3bc1e1b62",
            "a line that turns straight back": "e140d1428aa988f1",
            "layers one after another": "90e1a4e5eeba152a",
            "layers blurred in one direction, one after another": "f90a058a6207e012",
            "a layer at part opacity": "35c7b195e1362db4",
            "a layer cut by a blurred part": "983020fe97bd06f",
            "a layer cut out of what is behind": "e1eb119ad696d1f0",
            "a layer keeping only what is behind inside it": "e083d2f88f20d8cf",
            "a layer multiplied": "63b2788162a981",
            "as it stands": "6e6b70610360c685",
            "blend color": "41bcb8ebbdbd47ad",
            "blend color-burn": "34f64aa8eb66d51",
            "blend color-dodge": "55bc9aae1e18050b",
            "blend darken": "c5853b29a2aa6e17",
            "blend difference": "ffddebf82ee6866d",
            "blend exclusion": "89dca25cdce485c7",
            "blend hard-light": "e201d3929c9c09ef",
            "blend hue": "3ef5e6e4c08db019",
            "blend lighten": "e0f46c90b640cce1",
            "blend luminosity": "e569f20c59d8ef9f",
            "blend multiply": "c7d999ec472140c3",
            "blend normal": "ae45c42a7f49eac3",
            "blend overlay": "2533b72bbe01d361",
            "blend saturation": "e7d4e29aa749287f",
            "blend screen": "7dd674cb74a7f37b",
            "blend soft-light": "99195973e757aad1",
            "blur": "d211a00caa4cfcae",
            "blur reduced across only": "59eef931634fdbfc",
            "blur reduced by four": "7beb96a4dddf0f55",
            "blur reduced by two": "ca45909e48064e6c",
            "blur wide": "2a85e0065fce9bbb",
            "clip": "60da186fbc58e637",
            "curved fill": "3bd23da647053145",
            "displacement": "26978c668969578e",
            "fill": "94d8c503dbf22a68",
            "five grains": "20acb1569ea380ff",
            "glow": "cfb08d1f4e21c9d7",
            "grain": "f4e70de92954f06d",
            "grain after a blur, multiplied": "83a2d49d84cb01d2",
            "grain under a transform": "e0cc4aa515477fe1",
            "grains one after another": "7d28720f074a3ba3",
            "lens bevel": "ec914e0fb645a788",
            "lens miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown))))": "989cd825ad985586",
            "lens round": "f2c133017b9ea262",
            "linear": "6c38cce6dddc7627",
            "moved": "df414f81337daafd",
            "operator clear": "b9d558550ec8f3e",
            "operator copy": "92483d446bb4e16c",
            "operator destination": "9c0641228d50f799",
            "operator destination-atop": "b8e5f301ae867cc8",
            "operator destination-in": "527646cb211083ac",
            "operator destination-out": "f86a9b159a7d5367",
            "operator destination-over": "4c5c429777ce7c41",
            "operator lighter": "2e6d72fb1e7e8157",
            "operator source-atop": "15b15bea1d6f7b0f",
            "operator source-in": "e4418915c2e417dc",
            "operator source-out": "8e2d8c18b3a8cc7c",
            "operator source-over": "fb1a06e2ffd70f37",
            "operator xor": "3fc64b858f6b30cd",
            "radial": "57c4a8b08a1dd18f",
            "rectangles under a clip": "c5fff4740960761c",
            "reveal": "e3553af123e9834b",
            "smaller, from a finer sheet": "6d72fb2b8439f4ec",
            "threshold": "5fd230ab11b9a57c",
            "triangle bevel butt": "d5d7cd432aadedc3",
            "triangle bevel round": "d5d7cd432aadedc3",
            "triangle bevel square": "d5d7cd432aadedc3",
            "triangle miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) butt": "afaded81a7e97c0e",
            "triangle miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) round": "afaded81a7e97c0e",
            "triangle miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) square": "afaded81a7e97c0e",
            "triangle round butt": "7d656d18eca1fa48",
            "triangle round round": "7d656d18eca1fa48",
            "triangle round square": "7d656d18eca1fa48",
            "turned": "9e6624d8c7480151",
            "wide ring bevel": "1fc283dc66d56478",
            "wide ring miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown))))": "27d9b98b8ca30053",
            "wide ring round": "1fc283dc66d56478",
            "wide zigzag": "e135e05716fa7dea",
            "zigzag bevel butt": "df54ae86f4b057e2",
            "zigzag bevel round": "f02c78ae9823ac24",
            "zigzag bevel square": "b1cb2720bfc37c4b",
            "zigzag miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) butt": "c5fc204e8215009b",
            "zigzag miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) round": "2abe0a8acf55f015",
            "zigzag miter(limit: Scale.Scale<1, Swift.Double>(factors: Swift.InlineArray<1, Swift.Double>(_storage: (Unknown)))) square": "5442754dfbef5a3e",
            "zigzag round butt": "2e54e17d27c4a8e9",
            "zigzag round round": "805e8f8743873b6",
            "zigzag round square": "8db9805d86bd01f9",
        ]
    }
#endif
