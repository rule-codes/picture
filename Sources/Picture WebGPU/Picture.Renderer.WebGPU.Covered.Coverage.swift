#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered {

        enum Coverage {
            case computed([Float])
            case edges(Picture.Renderer.Edges)
        }
    }
#endif
