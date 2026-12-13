#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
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
