import Standard_Library_Extensions_Test_Support
import Testing

extension `Metal Tests` {
    @Suite
    struct `What does not fit the device is refused, and what does not fit one command is split` {}
}

#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Drawing
    @testable import Picture_Metal

    extension `Metal Tests`.`What does not fit the device is refused, and what does not fit one command is split` {
        typealias Tests = `Metal Tests`

        @Test(.hang, arguments: [0x10_0000, 0x8000_0000, 0x100_0000_0000] as [Cardinal])
        func `A frame too large for the device is refused`(side: Cardinal) async {
            guard let drawing = Picture.Drawing.metal() else { return }
            await #expect(throws: Picture.Renderer.Error.self) {
                try await drawing.draw([], width: side, height: side, over: Tests.cream.pixel, as: .working)
            }
        }

        @Test
        func `A size is the count times each, and refused where that does not fit`() throws {
            typealias Drawing = Picture.Renderer.Metal.Drawing
            #expect(try Drawing.size(0, 8) == 0)
            #expect(try Drawing.size(1, 8) == 8)
            #expect(try Drawing.size(.max / 8, 8) == .max / 8 * 8)
            #expect(try Drawing.size(.max, 1) == .max)
            #expect(throws: Picture.Renderer.Error.unsupported) { try Drawing.size(.max / 8 + 1, 8) }
            #expect(throws: Picture.Renderer.Error.unsupported) { try Drawing.size(.max, 2) }
        }

        @Test(arguments: [1, 2, 3, 65])
        func `More grains than one command takes are all drawn`(commands: Int) throws {
            let count = (commands - 1) * Picture.Renderer.Metal.Drawing.grains + 1
            let grains = (0..<count).map { Picture.Effect.grain(.init(seed: .init(UInt64($0), 9), amount: 0.02, size: 1.3)) }
            guard let drawn = try Tests.drawn([.layer(Picture.Layer(Tests.content, effects: grains))]) else { return }
            #expect(drawn.fallbacks.isEmpty)
            let agreement = Tests.agree(drawn.cpu, drawn.metal)
            #expect(agreement.agree, "\(count) grains: \(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one")
        }
    }
#endif
