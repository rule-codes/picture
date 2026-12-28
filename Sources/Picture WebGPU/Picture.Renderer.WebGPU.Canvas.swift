#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct Canvas {
            let box: Picture.Renderer.CPU.Box
            let place: UInt32
        }
    }

    extension Picture.Renderer.WebGPU.Canvas {
        static func words(in box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) -> Int {
            try Picture.Renderer.WebGPU.product(box.area, 2)
        }

        static func pixels(_ words: [UInt32]) -> [Picture.Pixel] {
            func half(_ word: UInt32, _ shift: UInt32) -> Float { Float(Float16(bitPattern: UInt16(truncatingIfNeeded: word >> shift))) }
            var pixels: [Picture.Pixel] = []
            pixels.reserveCapacity(words.count / 2)
            var rest = words.makeIterator()
            while let first = rest.next(), let second = rest.next() {
                pixels.append(Picture.Pixel(color: .init(red: half(first, 0), green: half(first, 16), blue: half(second, 0)), alpha: half(second, 16)))
            }
            return pixels
        }

        static func encoded(_ words: [UInt32]) -> [Pixel::Pixel.BGRA] {
            words.compactMap { word in
                Pixel::Pixel.BGRA(
                    blue: UInt8(truncatingIfNeeded: word),
                    green: UInt8(truncatingIfNeeded: word >> 8),
                    red: UInt8(truncatingIfNeeded: word >> 16),
                    alpha: UInt8(truncatingIfNeeded: word >> 24)
                )
            }
        }

        static func carried(_ words: [UInt32]?) -> [Picture.Pixel]? {
            guard let words else { return nil }
            return pixels(words)
        }

        static func raster(_ words: [UInt32]?, width: Cardinal, height: Cardinal) -> Raster<Picture.Pixel>? {
            guard let words else { return nil }
            do throws(Raster<Picture.Pixel>.Error) {
                return try Raster(width: width, height: height, pixels: pixels(words))
            } catch {
                return nil
            }
        }

        static func encoded(_ words: [UInt32]?, width: Cardinal, height: Cardinal) -> Raster<Pixel::Pixel.BGRA>? {
            guard let words else { return nil }
            do throws(Raster<Pixel::Pixel.BGRA>.Error) {
                return try Raster(width: width, height: height, pixels: encoded(words))
            } catch {
                return nil
            }
        }
    }
#endif
