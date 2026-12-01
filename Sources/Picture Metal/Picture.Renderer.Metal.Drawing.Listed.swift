#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// Triangles in memory the GPU reads, with what each tile of them lists.
        struct Listed {
            let rows: any MTLBuffer
            let offsets: any MTLBuffer
            let numbers: any MTLBuffer
        }
    }

    extension Picture.Renderer.Metal.Drawing.Listed {
        func bind(_ encoder: any MTLComputeCommandEncoder, from first: Int) {
            encoder.setBuffer(rows, offset: 0, index: first)
            encoder.setBuffer(offsets, offset: 0, index: first + 1)
            encoder.setBuffer(numbers, offset: 0, index: first + 2)
        }
    }
#endif
