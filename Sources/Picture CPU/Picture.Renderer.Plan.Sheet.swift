#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        package struct Sheet: Hashable, Sendable {
            package var box: Picture.Renderer.CPU.Box

            package var beneath: Int?
        }
    }
#endif
