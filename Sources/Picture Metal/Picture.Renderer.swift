#if Metal && canImport(Metal)
    public import Picture
    import Picture_CPU
    public import Picture_Drawing

    extension Picture.Renderer {
        /// The renderer on the GPU through Metal, or nil where the machine has none. It draws what the renderer in
        /// pure Swift draws, to within each effect's stated tolerance, and leaves to that renderer, on the same
        /// pixels, every part it cannot draw yet.
        public static var metal: Self? {
            metal(fallback: { _ in })
        }

        /// The renderer on the GPU through Metal, telling `fallback` each time it leaves a part of a picture to the
        /// renderer in pure Swift; nil where the machine has no GPU. It draws each picture alone, into a context
        /// of its own, on the calling thread, and waits there for the GPU: it keeps nothing between pictures.
        /// Whoever draws a run of pictures holds a `Picture.Renderer.Metal.Owner` and draws through it.
        public static func metal(
            fallback: @escaping @Sendable (Picture.Renderer.Metal.Fallback) -> Void
        ) -> Self? {
            guard Picture.Renderer.Metal.Device.shared != nil else { return nil }
            return Self(
                render: { (picture: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
                    guard var context = Picture.Renderer.Metal.Context() else { throw .device(.init("a command queue or a first buffer")) }
                    defer { for left in context.left() { fallback(left) } }
                    let number = try context.rendered(copy picture, over: raster, done: { _, _ in })
                    guard case .render(let drawn) = try context.stores.settle(giving: number) else { throw .unsupported }
                    raster = drawn
                },
                encode: { (picture: borrowing Picture, raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> in
                    guard var context = Picture.Renderer.Metal.Context() else { throw .device(.init("a command queue or a first buffer")) }
                    defer { for left in context.left() { fallback(left) } }
                    let number = try context.encoded(copy picture, over: raster, done: { _, _ in })
                    guard case .encode(let drawn) = try context.stores.settle(giving: number) else { throw .unsupported }
                    return drawn
                }
            )
        }
    }
#endif
