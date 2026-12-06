#if CPU
    package import Picture

    extension Picture.Pixel {
        /// The pixel's red, green, blue and alpha, as a GPU renderer's kernels read a pixel.
        package var lanes: SIMD4<Float> {
            SIMD4(color.red, color.green, color.blue, alpha)
        }
    }
#endif
