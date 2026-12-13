#if Metal && canImport(Metal)
    public import Picture
    import Picture_CPU
    public import Picture_Drawing

    extension Picture.Renderer {
        public static var metal: Self? {
            metal(fallback: { _ in })
        }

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
