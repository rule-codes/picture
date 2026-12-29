#if PNG
    import Byte
    import IEC
    import IEC_61966_2_1
    public import Picture
    public import W3C_PNG

    extension Raster where Pixel == Picture.Pixel {
        public init(_ image: W3C.PNG.Image) throws(Picture.PNG.Error) {
            guard Self.sRGB(image) else { throw .encoding }
            let depth = image.bitDepth
            let channels = image.colorType.channels
            let row = (image.width &* channels &* depth &+ 7) / 8
            let bytes = image.rawPixels
            let levels = UInt(1) << depth
            let maximum = levels &- 1
            let linear = (0..<levels).map { Float(IEC.`61966`.`2`.`1`.SRGB.TransferFunction.linear(Double($0) / Double(maximum))) }
            let palette = (image.palette ?? []).map { (entry: W3C.PNG.PaletteEntry) -> W3C.Compositing.Color<Float> in
                W3C.Compositing.Color(
                    red: IEC.`61966`.`2`.`1`.SRGB.Level.linear(entry.r.underlying),
                    green: IEC.`61966`.`2`.`1`.SRGB.Level.linear(entry.g.underlying),
                    blue: IEC.`61966`.`2`.`1`.SRGB.Level.linear(entry.b.underlying)
                )
            }
            let (size, overflow) = row.multipliedReportingOverflow(by: image.height)
            let pixel = { (x: Ordinal, y: Ordinal) throws(Picture.PNG.Error) -> Picture.Pixel in
                let start = Int(bitPattern: y) &* row
                let first = Int(bitPattern: x) &* channels
                let sample = { (channel: Int) -> Int in
                    Self.sample(bytes, start: start, index: first &+ channel, depth: depth)
                }
                let light = { (channel: Int) -> Float in linear[sample(channel)] }
                let alpha = { (channel: Int) -> Float in
                    Float(Double(sample(channel)) / Double(maximum))
                }
                switch image.colorType {
                case .grayscale:
                    let gray = light(0)
                    return Self.pixel(W3C.Compositing.Color(red: gray, green: gray, blue: gray), 1)

                case .grayscaleAlpha:
                    let gray = light(0)
                    return Self.pixel(W3C.Compositing.Color(red: gray, green: gray, blue: gray), alpha(1))

                case .rgb:
                    return Self.pixel(W3C.Compositing.Color(red: light(0), green: light(1), blue: light(2)), 1)

                case .rgba:
                    return Self.pixel(W3C.Compositing.Color(red: light(0), green: light(1), blue: light(2)), alpha(3))

                case .indexed:
                    let index = sample(0)
                    guard index >= 0, index < palette.count else { throw .index }
                    return Self.pixel(palette[index], 1)
                }
            }
            guard !overflow, size <= bytes.count,
                let raster = try Self(width: Cardinal(UInt(image.width)), height: Cardinal(UInt(image.height)), pixel)
            else { throw .size }
            self = raster
        }

        static func sRGB(_ image: W3C.PNG.Image) -> Swift.Bool {
            if let cicp = image.cicp { return cicp == .sRGB }
            if image.sRGB != nil { return true }
            if let gamma = image.gamma { return gamma == .sRGB }
            return true
        }

        static func sample(_ bytes: [Byte], start: Int, index: Int, depth: Int) -> Int {
            func byte(_ place: Int) -> Int { Int(bytes[place].underlying) }
            switch depth {
            case 16:
                let place = start &+ index &* 2
                return byte(place) << 8 | byte(place &+ 1)

            case 8:
                return byte(start &+ index)

            default:
                let bit = index &* depth
                return byte(start &+ bit / 8) >> (8 &- depth &- bit % 8) & ((1 << depth) &- 1)
            }
        }

        static func pixel(_ color: W3C.Compositing.Color<Float>, _ alpha: Float) -> Picture.Pixel {
            W3C.Compositing.Premultiplied(W3C.Compositing.Straight(color: color, alpha: alpha))
        }
    }
#endif
