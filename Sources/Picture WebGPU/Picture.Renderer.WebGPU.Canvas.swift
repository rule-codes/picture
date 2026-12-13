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
        static var words: Int { 2 }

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
