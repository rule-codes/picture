#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        /// Where an element draws: the transform from its space into raster space, the clip around it and its studio.
        package struct State: Hashable, Sendable {
            package var transform: Picture.Transform
            package var clip: Clipping
            package var studio: Picture.Studio
        }
    }
#endif
