#if WebGPU
    import Picture

    extension Picture.Renderer.WebGPU {
        /// What one dispatch of a kernel binds, by the number of each of the kernel's arguments in order: a place of
        /// the heap, or a small value, which goes to the heap in one block with the dispatch's other values.
        struct Bound {
            var slots: [Slot] = []
            var words: [UInt32] = []
        }
    }

    extension Picture.Renderer.WebGPU.Bound {
        enum Slot {
            case place(UInt32)
            case value(Int)
        }

        /// Binds a place of the heap as the next argument.
        mutating func place(_ place: UInt32) {
            slots.append(.place(place))
        }

        /// Binds words as the next argument.
        mutating func value(_ value: [UInt32]) {
            slots.append(.value(words.count))
            words += value.isEmpty ? [0] : value
        }

        mutating func value(_ value: Int32) { self.value([UInt32(bitPattern: value)]) }

        mutating func value(_ value: Float) { self.value([value.bitPattern]) }

        mutating func value(_ value: SIMD2<Int32>) { self.value([UInt32(bitPattern: value.x), UInt32(bitPattern: value.y)]) }

        mutating func value(_ value: SIMD2<Float>) { self.value([value.x.bitPattern, value.y.bitPattern]) }

        mutating func value(_ value: SIMD4<Int32>) { self.value((0..<4).map { UInt32(bitPattern: value[$0]) }) }

        mutating func value(_ value: SIMD4<UInt32>) { self.value((0..<4).map { value[$0] }) }

        mutating func value(_ value: SIMD4<Float>) { self.value((0..<4).map { value[$0].bitPattern }) }

        mutating func value(_ values: [SIMD4<Float>]) { self.value(values.flatMap { value in (0..<4).map { value[$0].bitPattern } }) }

        mutating func value(_ values: [SIMD4<UInt32>]) { self.value(values.flatMap { value in (0..<4).map { value[$0] } }) }

        mutating func value(_ values: [SIMD4<Int32>]) { self.value(values.flatMap { value in (0..<4).map { UInt32(bitPattern: value[$0]) } }) }

        /// Binds 64-bit integers as the next argument, each as its low word and then its high word.
        mutating func value(_ values: [UInt64]) {
            self.value(values.flatMap { [UInt32(truncatingIfNeeded: $0), UInt32(truncatingIfNeeded: $0 >> 32)] })
        }
    }
#endif
