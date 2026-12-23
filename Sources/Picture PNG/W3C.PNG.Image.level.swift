#if PNG
    import Byte
    import IEC
    import IEC_61966_2_1
    public import Picture
    public import W3C_PNG

    extension W3C.PNG.Image {
        public init(_ raster: Raster<Picture.Pixel>) throws(W3C.PNG.Image.Error) {
            var bytes: [Byte] = []
            bytes.reserveCapacity(raster.pixels.count * 4)
            for pixel in raster.pixels {
                let straight = W3C.Compositing.Straight(pixel)
                bytes.append(Byte(IEC.`61966`.`2`.`1`.SRGB.Level.encoded(straight.color.red)))
                bytes.append(Byte(IEC.`61966`.`2`.`1`.SRGB.Level.encoded(straight.color.green)))
                bytes.append(Byte(IEC.`61966`.`2`.`1`.SRGB.Level.encoded(straight.color.blue)))
                bytes.append(Self.level(straight.alpha))
            }
            try self.init(
                width: raster.width,
                height: raster.height,
                colorType: .rgba,
                bitDepth: 8,
                rawPixels: bytes,
                sRGB: .perceptual,
                gamma: .sRGB
            )
        }

        static func level(_ value: Float) -> Byte {
            Byte(UInt8(((value > 0 ? Swift.min(value, 1) : 0) * 255 + 0.5).rounded(.down)))
        }
    }
#endif
