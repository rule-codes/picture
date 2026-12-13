#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores.Flight {
        enum Reply {
            case render(Picture.Renderer.Metal.Canvas)
            case encode(Picture.Renderer.Metal.Canvas, Picture.Renderer.Metal.Drawing.Encoded, width: Cardinal, height: Cardinal)
        }
    }
#endif
