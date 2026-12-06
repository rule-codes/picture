#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// Working pixels over a box of raster space at a place of the heap: four half floats a pixel, premultiplied
        /// red, green, blue and alpha, in two words.
        struct Canvas {
            let box: Picture.Renderer.CPU.Box
            let place: UInt32
        }
    }

    extension Picture.Renderer.WebGPU.Canvas {
        /// The words a canvas takes on the heap for each pixel.
        static var words: Int { 2 }

        /// The working pixels of a canvas's words as the heap holds them.
        static func pixels(_ words: [UInt32]) -> [Picture.Pixel] {
            stride(from: 0, to: words.endIndex - 1, by: 2).map { index in
                func half(_ word: UInt32, _ shift: UInt32) -> Float { Float(Float16(bitPattern: UInt16(truncatingIfNeeded: word >> shift))) }
                let first = words[index]
                let second = words[index + 1]
                return Picture.Pixel(color: .init(red: half(first, 0), green: half(first, 16), blue: half(second, 0)), alpha: half(second, 16))
            }
        }
    }
#endif
