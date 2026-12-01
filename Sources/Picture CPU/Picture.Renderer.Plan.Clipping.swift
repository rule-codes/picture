#if CPU
    import Picture

    extension Picture.Renderer.Plan {
        /// What limits a drawing: nothing, the mask the canvas was given with the picture, or one of the plan's clips.
        package enum Clipping: Hashable, Sendable {
            case none
            case given
            case clip(Int)
        }
    }
#endif
