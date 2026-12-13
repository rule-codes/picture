public import Interface
public import Pixel
public import Raster
public import Renderer
public import W3C_Compositing

extension Picture {
    @Interface(.direct)
    public struct Renderer: Sendable, Picture.Renderer.Interface {
        public protocol Interface {
            func render(_ picture: borrowing Picture, into raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error)

            func encode(_ picture: borrowing Picture, _ raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA>
        }
    }
}

extension Picture.Renderer {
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

    public func encoded(_ picture: borrowing Picture, over raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> {
        try encode(picture, raster)
    }
}

extension Picture.Renderer {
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
}
