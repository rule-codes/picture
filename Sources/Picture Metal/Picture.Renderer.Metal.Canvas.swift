#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// Working pixels over a box of raster space in memory the CPU and the GPU share: the raster itself, or a
        /// layer's sheet, as `Picture.Renderer.CPU.Canvas` holds them.
        struct Canvas {
            let box: Picture.Renderer.CPU.Box
            let buffer: any MTLBuffer
        }
    }

    extension Picture.Renderer.Metal.Canvas {
        /// The box as the kernels read it: left, top, right, bottom.
        var corners: SIMD4<Int32> { Self.corners(box) }

        static func corners(_ box: Picture.Renderer.CPU.Box) -> SIMD4<Int32> { box.corners }

        /// The bytes a pixel takes in a canvas: four 16-bit floats, premultiplied red, green, blue and alpha.
        static var stride: Int { 8 }

        /// The canvas's pixels, read once the GPU has finished with it.
        /// The canvas's pixels as the GPU holds them, copied out of its memory as they are.
        var stored: [SIMD4<Float16>] {
            let count = box.area
            return unsafe [SIMD4<Float16>](unsafeUninitializedCapacity: count) { output, initialized in
                if count > 0, let base = output.baseAddress {
                    unsafe UnsafeMutableRawPointer(base).copyMemory(from: buffer.contents(), byteCount: count * MemoryLayout<SIMD4<Float16>>.stride)
                }
                initialized = count
            }
        }

        /// The working pixels of pixels as the GPU holds them.
        static func pixels(_ stored: [SIMD4<Float16>]) -> [Picture.Pixel] {
            stored.map { held in
                let lanes = SIMD4<Float>(held)
                return Picture.Pixel(color: .init(red: lanes.x, green: lanes.y, blue: lanes.z), alpha: lanes.w)
            }
        }

        var pixels: [Picture.Pixel] {
            let count = box.area
            let stored = unsafe buffer.contents().assumingMemoryBound(to: SIMD4<Float16>.self)
            return (0..<count).map { index in
                let lanes = unsafe SIMD4<Float>(stored[index])
                return Picture.Pixel(color: .init(red: lanes.x, green: lanes.y, blue: lanes.z), alpha: lanes.w)
            }
        }

        /// Puts pixels in place of the canvas's own, once the GPU has finished with it.
        func write(_ pixels: [Picture.Pixel]) {
            precondition(pixels.count == box.area, "A canvas holds one pixel for each pixel of its box")
            let stored = unsafe buffer.contents().assumingMemoryBound(to: SIMD4<Float16>.self)
            for (index, pixel) in pixels.enumerated() {
                unsafe stored[index] = Self.stored(pixel)
            }
        }

        /// A pixel as a canvas stores it.
        static func stored(_ pixel: Picture.Pixel) -> SIMD4<Float16> {
            SIMD4<Float16>(Picture.Renderer.Metal.Drawing.lanes(pixel))
        }
    }
#endif
