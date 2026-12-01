#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores {
        /// A set of commands sent and not yet finished, or waiting for others to end to be sent: its end, the buffers whose last use is among them, the kept parts'
        /// sheets they read, the layers' sheets they draw, and the caller waiting for the picture they draw.
        struct Flight {
            let finish: Picture.Renderer.Metal.Finish
            var returning: [any MTLBuffer]
            var reading: [Int]
            var drawn: [(key: Picture.Renderer.Metal.Sheets.Key, kept: Picture.Renderer.Metal.Sheets.Kept)]
            var reply: Reply?
            /// The bytes of the buffers given back, and of the sheets kept, once it finishes.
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
