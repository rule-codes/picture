import IEC_61966_Pixel
public import Pixel

extension Pixel::Pixel.BGRA {
    /// A picture's working pixel as an encoded pixel: linear light into sRGB, 32-bit components into
    /// eight bits, as `Pixel.BGRA.init(linear:green:blue:alpha:)` says.
    public init(_ pixel: Picture.Pixel) {
        self.init(linear: pixel.color.red, green: pixel.color.green, blue: pixel.color.blue, alpha: pixel.alpha)
    }
}
