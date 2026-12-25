#if Drawing
    public import Picture

    extension Picture.Drawing {
        public enum Pixels: Sendable, Hashable {
            case working(Raster<Picture.Pixel>)
            case encoded(Raster<Pixel::Pixel.BGRA>)
        }
    }
#endif
