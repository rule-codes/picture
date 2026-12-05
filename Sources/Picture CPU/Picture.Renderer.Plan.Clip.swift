#if CPU
    package import Direction
    package import Picture

    extension Picture.Renderer.Plan {
        /// A group's clip: its path in raster space under its rule, over the pixels it may leave open, within the
        /// clip around it.
        package struct Clip: Hashable, Sendable {
            package var path: Picture.Plane.Path
            package var rule: Direction::Direction.Winding.Rule
            package var area: Picture.Renderer.CPU.Box
            package var outer: Clipping
        }
    }
#endif
