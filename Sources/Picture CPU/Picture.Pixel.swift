#if CPU
    package import Picture

    extension Picture.Pixel {
        package var lanes: SIMD4<Float> {
            SIMD4(color.red, color.green, color.blue, alpha)
        }
    }
#endif
