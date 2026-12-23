import IEC_61966_2_1_Pixel
public import Pixel
public import W3C_Compositing

extension W3C.Compositing.Premultiplied where Scalar == Float {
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
