#if CPU
    import Cache
    package import Picture

    extension Picture.Renderer.CPU.Cache {
        package struct Key: Hashable, Sendable {
            package let source: Picture.Image.Source
            package let studio: Picture.Studio

            package init(_ source: Picture.Image.Source, under studio: Picture.Studio = .dark) {
                self.source = source
                self.studio = studio
            }
        }
    }
#endif
