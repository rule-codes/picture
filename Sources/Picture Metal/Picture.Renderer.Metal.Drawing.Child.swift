#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// A sheet as the kernels that fold read it, field for field as `Child` in the kernels' source.
        struct Child {
            var box: SIMD4<Int32> = .zero
            var mode: SIMD4<Int32> = .zero
            var across: SIMD4<Float> = .zero
            var down: SIMD4<Float> = .zero
            var maskBox: SIMD4<Int32> = .zero
            var maskAcross: SIMD4<Float> = .zero
            var maskDown: SIMD4<Float> = .zero
            var coverBox: SIMD4<Int32> = .zero
            var grainAcross: SIMD4<Float> = .zero
            var grainDown: SIMD4<Float> = .zero
            var grain0: SIMD4<Float> = .zero
            var grain1: SIMD4<Float> = .zero
            var grain2: SIMD4<Float> = .zero
            var grain3: SIMD4<Float> = .zero
            var seed0: SIMD2<UInt64> = .zero
            var seed1: SIMD2<UInt64> = .zero
            var seed2: SIMD2<UInt64> = .zero
            var seed3: SIMD2<UInt64> = .zero
            var counts: SIMD4<Int32> = .zero
            var opacity: SIMD4<Float> = .zero
        }
    }

    extension Picture.Renderer.Metal.Drawing.Child {
        /// Sets the grains applied to the sheet's pixels, at most `Drawing.grains`, under a layer's transform.
        mutating func grain(_ grains: [Picture.Effect.Grain], under transform: Picture.Transform) throws(Picture.Renderer.Error) {
            counts.y = Int32(grains.count)
            guard !grains.isEmpty else { return }
            let back = try Picture.Renderer.Metal.Drawing.rows(state: transform, inverted: true)
            grainAcross = back.across
            grainDown = back.down
            let most = Picture.Renderer.Metal.Drawing.grains
            let shapes = grains.map { SIMD4<Float>(Float($0.size), Float($0.amount), 0, 0) } + [SIMD4<Float>](repeating: .zero, count: most)
            let seeds = grains.map { SIMD2<UInt64>($0.seed.first, $0.seed.second) } + [SIMD2<UInt64>](repeating: .zero, count: most)
            (grain0, grain1, grain2, grain3) = (shapes[0], shapes[1], shapes[2], shapes[3])
            (seed0, seed1, seed2, seed3) = (seeds[0], seeds[1], seeds[2], seeds[3])
        }
    }
#endif
