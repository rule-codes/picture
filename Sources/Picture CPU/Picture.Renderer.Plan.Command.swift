#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        package enum Command: Hashable, Sendable {
            case shape(Picture.Shape, on: Int, state: Int)
            case sprites(Picture.Sprites, on: Int, state: Int)
            case scene(Picture.Scene, on: Int, state: Int)
            case pane(Picture.Glass.Pane, on: Int, state: Int)

            case layer(Picture.Layer, on: Int, state: Int)

            case clip(Int)
            case unclip(Int)

            case open(Int)

            case step(Step)

            case composite(Int)
        }
    }
#endif
