#if CPU
    import Picture

    extension Picture.Renderer.CPU.Canvas {
        /// The pixels of a canvas, written in place by a pass that walks them band by band or tile by tile.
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
        /// The fewest pixels a band of rows holds.
        static let worth: Int = 1 << 14

        /// The rows of a band, so that a band holds about `worth` pixels. A band is the unit a pass that keeps
        /// what it learns along the way starts afresh at, so the bands, not the order they are walked in, decide
        /// its pixels.
        static func rows(across width: Int) -> Int {
            Swift.max(1, worth / Swift.max(width, 1))
        }
    }
#endif
