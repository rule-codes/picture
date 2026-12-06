#if WebGPU
    import Picture

    extension Picture.Renderer.WebGPU.Bound {
        enum Slot {
            case place(UInt32)
            case value(Int)
        }
    }
#endif
