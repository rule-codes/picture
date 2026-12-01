#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        /// One thing done while a picture is drawn.
        package enum Command: Hashable, Sendable {
            /// An element drawn on a sheet in a state.
            case shape(Picture.Shape, on: Int, state: Int)
            case sprites(Picture.Sprites, on: Int, state: Int)
            case scene(Picture.Scene, on: Int, state: Int)
            case pane(Picture.Glass.Pane, on: Int, state: Int)

            /// A layer left whole, drawn on a sheet in a state: only in a plan whose layers are left whole.
            case layer(Picture.Layer, on: Int, state: Int)

            /// A clip begins to limit what is drawn, and ends.
            case clip(Int)
            case unclip(Int)

            /// A layer's content sheet begins, transparent.
            case open(Int)

            /// A step of a layer's effects is applied.
            case step(Step)

            /// A layer's last sheet is put onto the sheet the layer stands on.
            case composite(Int)
        }
    }
#endif
