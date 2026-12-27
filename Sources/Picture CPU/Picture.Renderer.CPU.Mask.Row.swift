#if CPU
    import Picture

    extension Picture.Renderer.CPU.Mask {
        @unsafe struct Row {
            let left: Int
            let right: Int
            let base: UnsafePointer<Float>?
            let present: Bool
        }
    }

    extension Picture.Renderer.CPU.Mask.Row {
        @inline(__always)
        func share(_ x: Int) -> Float? {
            guard unsafe present else { return nil }
            guard unsafe x >= left, unsafe x < right, let base = unsafe base else { return 0 }
            return unsafe base[x &- left]
        }
    }
#endif
