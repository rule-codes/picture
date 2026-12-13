#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores {
        struct Flight {
            let finish: Picture.Renderer.Metal.Finish
            var returning: [any MTLBuffer]
            var reading: [Int]
            var drawn: [(key: Picture.Renderer.Metal.Sheets.Key, kept: Picture.Renderer.Metal.Sheets.Kept)]
            var reply: Reply?
            let bytes: Int

            init(
                finish: Picture.Renderer.Metal.Finish,
                returning: [any MTLBuffer],
                reading: [Int],
                drawn: [(key: Picture.Renderer.Metal.Sheets.Key, kept: Picture.Renderer.Metal.Sheets.Kept)]
            ) {
                self.finish = finish
                self.returning = returning
                self.reading = reading
                self.drawn = drawn
                self.bytes = returning.reduce(0) { $0 + $1.length } + drawn.reduce(0) { $0 + $1.kept.sheet.buffer.length }
            }
        }
    }

#endif
