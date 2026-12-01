#if Drawing
    public import Picture

    extension Picture.Drawing {
        /// A frame's pixels, in the form they were asked for.
        public enum Pixels: Sendable, Equatable {
            case working(Raster<Picture.Pixel>)
            case encoded(Raster<Pixel::Pixel.BGRA>)
        }
    }
#endif
