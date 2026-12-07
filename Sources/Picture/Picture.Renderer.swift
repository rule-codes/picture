public import Pixel
public import Raster
public import Renderer
public import W3C_Compositing
public import Witness_Macro

extension Picture {
    /// The operation that draws a picture into a raster of working pixels, as a value that can be replaced.
    @Witness
    public struct Renderer: Sendable {
        public var render: @Sendable (_ picture: borrowing Picture, _ raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Void

        /// Draws a picture over a raster and gives the result as encoded pixels: what `render` draws, each pixel
        /// encoded by `Pixel.BGRA.init(_:)`. A renderer that encodes them itself (a GPU, which then reads
        /// back a quarter of the bytes) gives its own; `init(render:)` encodes on the CPU.
        public var encode: @Sendable (_ picture: borrowing Picture, _ raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA>
    }
}

extension Picture.Renderer {
    /// A renderer that draws with `render` and encodes what it draws on the CPU, pixel by pixel.
    public init(render: @escaping @Sendable (_ picture: borrowing Picture, _ raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Void) {
        self.init(
            render: render,
            encode: { (picture: borrowing Picture, raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> in
                var drawn = raster
                try render(picture, &drawn)
                return drawn.map { Pixel::Pixel.BGRA($0) }
            }
        )
    }

    /// A picture drawn over a raster, as encoded pixels.
    public func encoded(_ picture: borrowing Picture, over raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> {
        try encode(picture, raster)
    }
}

extension Picture.Renderer {
    /// The renderer that draws nothing and fails with `.absent`.
    public static var absent: Self {
        Self(render: { (_: borrowing Picture, _: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
            throw .absent
        })
    }
}

extension Picture.Renderer: Renderer::Renderer.`Protocol` {
    public typealias Input = Picture
    public typealias Context = Raster<Picture.Pixel>
    public typealias Failure = Picture.Renderer.Error

    public borrowing func render(_ input: borrowing Picture, into context: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) {
        try self.render(input, &context)
    }
}
