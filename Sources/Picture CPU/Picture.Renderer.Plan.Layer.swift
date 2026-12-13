#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        package struct Layer: Hashable, Sendable {
            package var layer: Picture.Layer

            package var state: Int
            package var inner: Int

            package var onto: Int
            package var content: Int
            package var result: Int

            package var target: Picture.Renderer.CPU.Box
            package var visit: Picture.Renderer.CPU.Box

            package var span: Range<Int>
        }
    }
#endif
