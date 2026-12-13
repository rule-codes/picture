#if CPU
    import Picture

    extension Picture.Renderer.CPU.Canvas {
        @unsafe struct Pixels {
            let base: UnsafeMutablePointer<Picture.Pixel>
        }
    }

    extension Picture.Renderer.CPU.Canvas.Pixels {
        subscript(index: Int) -> Picture.Pixel {
            get { unsafe base[index] }
            nonmutating set { unsafe base[index] = newValue }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        static let worth: Int = 1 << 14

        static func rows(across width: Int) -> Int {
            Swift.max(1, worth / Swift.max(width, 1))
        }
    }
#endif
