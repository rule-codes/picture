import IEC_61966_2_1_Pixel
public import Pixel

extension Pixel::Pixel.BGRA {
    public init(_ pixel: Picture.Pixel) {
        self.init(linear: pixel.color.red, green: pixel.color.green, blue: pixel.color.blue, alpha: pixel.alpha)
    }
}
