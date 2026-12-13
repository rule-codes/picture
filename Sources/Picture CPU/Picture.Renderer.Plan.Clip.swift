#if CPU
    package import Direction
    package import Picture

    extension Picture.Renderer.Plan {
        package struct Clip: Hashable, Sendable {
            package var path: Picture.Plane.Path
            package var rule: Direction::Direction.Winding.Rule
            package var area: Picture.Renderer.CPU.Box
            package var outer: Clipping
        }
    }
#endif
