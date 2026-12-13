#if CPU
    import Picture

    extension Picture.Renderer.Plan {
        package enum Clipping: Hashable, Sendable {
            case none
            case given
            case clip(Int)
        }
    }
#endif
