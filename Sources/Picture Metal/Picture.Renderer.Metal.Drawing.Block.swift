#if Metal && canImport(Metal)
    import Hash_Table_Primitive
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// A block of noise lattice points, from a corner, as the displacement kernel indexes it; a size of zero
        /// means no block.
        struct Block {
            var origin: SIMD4<UInt32>
            var size: SIMD4<Int32>
        }
    }
#endif
