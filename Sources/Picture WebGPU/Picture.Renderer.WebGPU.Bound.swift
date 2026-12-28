#if WebGPU
    import Picture

    extension Picture.Renderer.WebGPU {
        struct Bound {
            var slots: [Slot] = []
            var words: [UInt32] = []
        }
    }

    extension Picture.Renderer.WebGPU.Bound {

        mutating func place(_ place: UInt32) {
            slots.append(.place(place))
        }

        mutating func value(_ value: [UInt32]) {
            slots.append(.value(words.count))
            words += value.isEmpty ? [0] : value
        }

        mutating func value(_ value: Int32) { self.value([UInt32(bitPattern: value)]) }

        mutating func value(_ value: Float) { self.value([value.bitPattern]) }

        mutating func value(_ value: SIMD2<Int32>) { self.value([UInt32(bitPattern: value.x), UInt32(bitPattern: value.y)]) }

        mutating func value(_ value: SIMD2<Float>) { self.value([value.x.bitPattern, value.y.bitPattern]) }

        mutating func value(_ value: SIMD4<Int32>) { self.value([UInt32(bitPattern: value.x), UInt32(bitPattern: value.y), UInt32(bitPattern: value.z), UInt32(bitPattern: value.w)]) }

        mutating func value(_ value: SIMD4<UInt32>) { self.value([value.x, value.y, value.z, value.w]) }

        mutating func value(_ value: SIMD4<Float>) { self.value([value.x.bitPattern, value.y.bitPattern, value.z.bitPattern, value.w.bitPattern]) }

        mutating func value(_ values: [SIMD4<Float>]) { self.value(values.flatMap { [$0.x.bitPattern, $0.y.bitPattern, $0.z.bitPattern, $0.w.bitPattern] }) }

        mutating func value(_ values: [SIMD4<UInt32>]) { self.value(values.flatMap { [$0.x, $0.y, $0.z, $0.w] }) }

        mutating func value(_ values: [SIMD4<Int32>]) { self.value(values.flatMap { [UInt32(bitPattern: $0.x), UInt32(bitPattern: $0.y), UInt32(bitPattern: $0.z), UInt32(bitPattern: $0.w)] }) }

        mutating func value(_ values: [UInt64]) {
            self.value(values.flatMap { [UInt32(truncatingIfNeeded: $0), UInt32(truncatingIfNeeded: $0 >> 32)] })
        }
    }
#endif
