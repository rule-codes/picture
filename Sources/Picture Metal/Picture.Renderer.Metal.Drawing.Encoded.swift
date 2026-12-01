#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// A canvas's pixels encoded on the GPU, four bytes each, read once the commands have finished.
        struct Encoded {
            let buffer: any MTLBuffer
        }
    }

    extension Picture.Renderer.Metal.Drawing.Encoded {
        func pixels(_ count: Int) -> [Pixel::Pixel.BGRA] {
            unsafe [Pixel::Pixel.BGRA](unsafeUninitializedCapacity: count) { output, initialized in
                if count > 0, let base = output.baseAddress {
                    unsafe UnsafeMutableRawPointer(base).copyMemory(from: buffer.contents(), byteCount: count * 4)
                }
                initialized = count
            }
        }
    }
#endif
