#if CPU
    import Cache
    package import Picture

    extension Picture.Renderer.CPU.Cache {
        /// What a kept raster is found by: the source it was drawn from and the studio it was drawn under, the one
        /// in effect where its image stands. Two lights never share a raster.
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
