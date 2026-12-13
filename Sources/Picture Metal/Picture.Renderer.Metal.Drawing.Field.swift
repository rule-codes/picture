#if Metal && canImport(Metal)
    import Hash
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        struct Field {
            var backAcross: SIMD4<Float>
            var backDown: SIMD4<Float>
            var forthAcross: SIMD4<Float>
            var forthDown: SIMD4<Float>
            var field: SIMD4<Float>
            var seeds: SIMD4<UInt64>
            let across: any MTLBuffer
            let along: any MTLBuffer
            var origins: [SIMD4<UInt32>]
            var sizes: [SIMD4<Int32>]
        }
    }

    extension Picture.Renderer.Metal.Drawing.Field {
        mutating func bind(_ encoder: any MTLComputeCommandEncoder, from first: Int) {
            unsafe encoder.setBytes(&backAcross, length: 16, index: first)
            unsafe encoder.setBytes(&backDown, length: 16, index: first + 1)
            unsafe encoder.setBytes(&forthAcross, length: 16, index: first + 2)
            unsafe encoder.setBytes(&forthDown, length: 16, index: first + 3)
            unsafe encoder.setBytes(&field, length: 16, index: first + 4)
            unsafe encoder.setBytes(&seeds, length: 32, index: first + 5)
            encoder.setBuffer(across, offset: 0, index: first + 6)
            encoder.setBuffer(along, offset: 0, index: first + 7)
            unsafe encoder.setBytes(&origins, length: 32, index: first + 8)
            unsafe encoder.setBytes(&sizes, length: 32, index: first + 9)
        }
    }
#endif
