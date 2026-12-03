import IEC_61966_Pixel
public import Pixel
public import W3C_Compositing

extension W3C.Compositing.Premultiplied where Scalar == Float {
    /// An encoded pixel as a working pixel. An opaque pixel's components are sRGB levels as they stand, and each
    /// becomes `Pixel.BGRA.linear(_:)` of its level, which is within a millionth of what
    /// `Picture.Color(_:)` of the pixel gives; any other pixel is that colour as a working pixel.
    public init(_ pixel: Pixel::Pixel.BGRA) {
        guard pixel.alpha == 255 else {
            self = Picture.Color(pixel).pixel
            return
        }
        self.init(
            color: .init(
                red: Pixel::Pixel.BGRA.linear(pixel.red),
                green: Pixel::Pixel.BGRA.linear(pixel.green),
                blue: Pixel::Pixel.BGRA.linear(pixel.blue)
            ),
            alpha: 1
        )
    }
}
