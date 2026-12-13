#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        package struct State: Hashable, Sendable {
            package var transform: Picture.Transform
            package var clip: Clipping
            package var studio: Picture.Studio
        }
    }
#endif
