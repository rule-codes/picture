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
#endif
