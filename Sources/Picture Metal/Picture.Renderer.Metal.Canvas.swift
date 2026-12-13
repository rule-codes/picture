#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        struct Canvas {
            let box: Picture.Renderer.CPU.Box
            let buffer: any MTLBuffer
        }
    }

    extension Picture.Renderer.Metal.Canvas {
        var corners: SIMD4<Int32> { Self.corners(box) }

        static func corners(_ box: Picture.Renderer.CPU.Box) -> SIMD4<Int32> { box.corners }

        static var stride: Int { 8 }

        var stored: [SIMD4<Float16>] {
            let count = box.area
            return unsafe [SIMD4<Float16>](unsafeUninitializedCapacity: count) { output, initialized in
                if count > 0, let base = output.baseAddress {
                    unsafe UnsafeMutableRawPointer(base).copyMemory(from: buffer.contents(), byteCount: count * MemoryLayout<SIMD4<Float16>>.stride)
                }
                initialized = count
            }
        }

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

        func write(_ pixels: [Picture.Pixel]) {
            precondition(pixels.count == box.area, "A canvas holds one pixel for each pixel of its box")
            let stored = unsafe buffer.contents().assumingMemoryBound(to: SIMD4<Float16>.self)
            for (index, pixel) in pixels.enumerated() {
                unsafe stored[index] = Self.stored(pixel)
            }
        }

        static func stored(_ pixel: Picture.Pixel) -> SIMD4<Float16> {
            SIMD4<Float16>(Picture.Renderer.Metal.Drawing.lanes(pixel))
        }
    }
#endif
