#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        /// One step of a layer's effect: the effect under the layer's transform, which of the effect's steps it is,
        /// and the sheets it reads and makes. A step that changes each pixel from that pixel alone, over the same
        /// box, makes the sheet it reads.
        package struct Step: Hashable, Sendable {
            package var layer: Int
            package var effect: Picture.Effect
            package var transform: Picture.Transform
            package var ordinal: Int
            package var from: Int
            package var to: Int
        }
    }
#endif
