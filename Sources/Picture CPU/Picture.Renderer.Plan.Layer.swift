#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        /// A layer that is drawn: its content on a sheet of its own, its effects' steps from sheet to sheet, and the
        /// last sheet put onto the sheet the layer stands on.
        package struct Layer: Hashable, Sendable {
            /// The layer as the picture holds it.
            package var layer: Picture.Layer

            /// Where the layer stands, and where its content draws: under the same transform, with no clip.
            package var state: Int
            package var inner: Int

            /// The sheet it goes onto, the sheet its content is drawn on, and the sheet its last step leaves.
            package var onto: Int
            package var content: Int
            package var result: Int

            /// The pixels of `onto` the layer may change, and those its composite visits.
            package var target: Picture.Renderer.CPU.Box
            package var visit: Picture.Renderer.CPU.Box

            /// Its commands' places, from its `open` to its `composite`.
            package var span: Range<Int>
        }
    }
#endif
