import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A renderer is a value that draws a picture into a raster` {}
}

extension `Picture Tests`.`A renderer is a value that draws a picture into a raster` {
    typealias Tests = `Picture Tests`
    typealias Canvas = Raster<Picture.Pixel>

    static let picture: Picture = [Tests.shape(2, .white), Tests.shape(1, .black)]

    static let counting = Picture.Renderer(render: { (picture: borrowing Picture, raster: inout Canvas) throws(Picture.Renderer.Error) in
        guard picture.elements.count <= Int(clamping: raster.width) else { throw .unsupported }
        for index in picture.elements.indices {
            do throws(Canvas.Error) {
                try raster.replace(x: Ordinal(UInt(index)), y: .zero, with: Tests.pixel(1, 1, 1, 1))
            } catch {
                throw .unsupported
            }
        }
    })

    static func draw<Operation: Renderer.`Protocol`>(
        _ input: borrowing Operation.Input,
        with operation: borrowing Operation,
        into context: inout Operation.Context
    ) throws(Operation.Failure) {
        try operation.render(input, into: &context)
    }

    static func blank() -> Canvas {
        Canvas(width: 3, height: 2) { _, _ in .transparent } ?? .empty
    }

    @Test
    func `The operation takes the picture borrowed and the raster inout, and fails with the renderer's error`() throws {
        var raster = Self.blank()
        try Self.counting.render(Self.picture, into: &raster)
        #expect(raster.pixels.map(\.alpha) == [1, 1, 0, 0, 0, 0])
        var small = try Canvas(width: 1, height: 1, repeating: .transparent)
        #expect(throws: Picture.Renderer.Error.unsupported) { try Self.counting.render(Self.picture, into: &small) }
        #expect(small.pixels == [.transparent])
    }

    @Test
    func `It is a renderer of swift-renderer, and the macro's method is the protocol's`() throws {
        var first = Self.blank()
        try Self.draw(Self.picture, with: Self.counting, into: &first)
        var second = Self.blank()
        try Self.counting.render(Self.picture, into: &second)
        #expect(first.pixels.map(\.alpha) == [1, 1, 0, 0, 0, 0])
        #expect(second == first)
        var small = try Canvas(width: 1, height: 1, repeating: .transparent)
        #expect(throws: Picture.Renderer.Error.unsupported) { try Self.draw(Self.picture, with: Self.counting, into: &small) }
    }

    @Test
    func `The absent renderer draws nothing and fails with absent`() throws {
        var raster = try Canvas(width: 2, height: 1, repeating: Tests.pixel(0, 0, 1, 1))
        #expect(throws: Picture.Renderer.Error.absent) { try Picture.Renderer.absent.render(Self.picture, into: &raster) }
        #expect(throws: Picture.Renderer.Error.absent) { try Picture.Renderer.absent.render(Picture.empty, into: &raster) }
        #expect(raster.pixels == [Tests.pixel(0, 0, 1, 1), Tests.pixel(0, 0, 1, 1)])
    }

    @Test
    func `A renderer and its errors are sendable, and errors compare and hash`() {
        func sendable<Value: Sendable>(_: Value.Type) -> Bool { true }
        #expect(sendable(Picture.Renderer.self))
        #expect(sendable(Picture.Renderer.Error.self))
        #expect(Picture.Renderer.Error.absent != .unsupported)
        #expect(Picture.Renderer.Error.path(.width) == .path(.width))
        #expect(Picture.Renderer.Error.path(.width) != .path(.limit))
        #expect(Set([Picture.Renderer.Error.absent, .absent, .unsupported, .path(.width), .path(.width)]).count == 3)
    }
}

extension `Picture Tests`.`A renderer is a value that draws a picture into a raster` {
    @Test
    func `A renderer given only how it draws encodes what it draws, and leaves the raster it is given`() throws {
        let blank = Self.blank()
        var drawn = blank
        try Self.counting.render(Self.picture, into: &drawn)
        let encoded = try Self.counting.encoded(Self.picture, over: blank)
        #expect(encoded == drawn.map { Pixel::Pixel.BGRA($0) })
        #expect(blank.pixels.allSatisfy { $0 == .transparent })
        #expect(Raster<Picture.Pixel>(encoded) == encoded.map { Picture.Pixel($0) })
        #expect(throws: Picture.Renderer.Error.unsupported) {
            try Self.counting.encoded(Self.picture, over: Canvas(width: 1, height: 1, repeating: .transparent))
        }
    }

    @Test
    func `A device's error names the call, and the reason when there is one`() {
        #expect(Picture.Renderer.Error.Device("makeBuffer").description == "makeBuffer gave nothing")
        #expect(Picture.Renderer.Error.Device("makeLibrary", reason: "no source").description == "makeLibrary: no source")
    }
}
