import Shader

extension `Metal Tests` {
    struct Case {
        var name: String
        var columns: Int
        var rows: Int
        var arguments: [Int: [UInt8]] = [:]
        var written: [Int] = [0]
        var kinds: [Int: Element] = [:]
        var crossed = 0.0
        var run: (Shader.Arguments, Shader.Grid) -> Void
        var single: (Shader.Arguments, Shader.Place) -> Void

        init<Kernel: Shader.Kernel>(_ name: String, _ kernel: Kernel.Type, columns: Int, rows: Int) {
            self.name = name
            self.columns = columns
            self.rows = rows
            run = { arguments, grid in kernel.init(arguments).run(over: grid) }
            single = { arguments, place in kernel.init(arguments).run(at: place) }
        }
    }
}

extension `Metal Tests`.Case {
    enum Element {
        case half
        case float
        case byte
        case whole

        init(_ type: Any.Type) {
            switch ObjectIdentifier(type) {
            case ObjectIdentifier(Float16.self), ObjectIdentifier(SIMD2<Float16>.self), ObjectIdentifier(SIMD4<Float16>.self):
                self = .half

            case ObjectIdentifier(Float.self), ObjectIdentifier(SIMD2<Float>.self), ObjectIdentifier(SIMD4<Float>.self):
                self = .float

            case ObjectIdentifier(UInt8.self), ObjectIdentifier(SIMD4<UInt8>.self), ObjectIdentifier(UInt32.self):
                self = .byte

            default:
                self = .whole
            }
        }

        func wrong(_ drawn: [UInt8], _ wanted: [UInt8]) -> Int {
            switch self {
            case .half:
                return stride(from: 0, to: wanted.indices.last ?? 0, by: 2).count { place in
                    abs(Self.half(drawn, place) - Self.half(wanted, place)) > 2
                        && Self.apart(Float(Self.value(drawn, place)), Float(Self.value(wanted, place)))
                }

            case .float:
                return stride(from: 0, to: wanted.count - 3, by: 4).count { place in
                    abs(Self.single(drawn, place) - Self.single(wanted, place)) > 2 << 13
                        && Self.apart(Float(bitPattern: Self.word(drawn, place)), Float(bitPattern: Self.word(wanted, place)))
                }

            case .byte:
                return wanted.indices.count { abs(Int(drawn[$0]) - Int(wanted[$0])) > 1 }

            case .whole:
                return wanted.indices.count { drawn[$0] != wanted[$0] }
            }
        }

        func values(_ bytes: [UInt8]) -> [Double] {
            switch self {
            case .half: stride(from: 0, to: bytes.count, by: 2).map { Double(Self.value(bytes, $0)) }
            case .float: stride(from: 0, to: bytes.count, by: 4).map { Double(Float(bitPattern: Self.word(bytes, $0))) }
            case .byte, .whole: bytes.map(Double.init)
            }
        }

        static func half(_ bytes: [UInt8], _ place: Int) -> Int {
            let bits = Int(UInt16(bytes[place]) | UInt16(bytes[place + 1]) << 8)
            return bits & 0x8000 == 0 ? bits : -(bits & 0x7FFF) - 1
        }

        static func single(_ bytes: [UInt8], _ place: Int) -> Int {
            let bits = Int(word(bytes, place))
            return bits & 0x8000_0000 == 0 ? bits : -(bits & 0x7FFF_FFFF) - 1
        }

        static func value(_ bytes: [UInt8], _ place: Int) -> Float16 {
            Float16(bitPattern: UInt16(bytes[place]) | UInt16(bytes[place + 1]) << 8)
        }

        static func word(_ bytes: [UInt8], _ place: Int) -> UInt32 {
            (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[place + $1]) << (8 * $1) }
        }

        static func apart(_ drawn: Float, _ wanted: Float) -> Bool {
            guard drawn.isFinite, wanted.isFinite else { return drawn.bitPattern != wanted.bitPattern }
            return abs(drawn - wanted) > 0x1p-10
        }
    }

    mutating func bind<Value>(_ number: Int, _ elements: [Value]) {
        arguments[number] = elements.withUnsafeBytes { unsafe [UInt8]($0) }
        kinds[number] = Element(Value.self)
    }

    mutating func bind<Value>(_ number: Int, _ element: Value) { bind(number, [element]) }

    func swift() -> [[UInt8]] {
        let blocks: [UnsafeMutableRawBufferPointer] = unsafe (0...(arguments.keys.max() ?? 0)).map { number in
            let bytes = arguments[number] ?? [0, 0, 0, 0]
            let block = UnsafeMutableRawBufferPointer.allocate(byteCount: bytes.count, alignment: 32)
            unsafe block.copyBytes(from: bytes)
            return unsafe block
        }
        unsafe run(.init(blocks.compactMap(\.baseAddress)), .init(columns: UInt32(columns), rows: UInt32(rows)))
        let made = written.map { unsafe [UInt8](blocks[$0]) }
        for unsafe block in unsafe blocks { unsafe block.deallocate() }
        return made
    }

    func weighed(_ made: [[UInt8]]) -> Double {
        var sum = 0.0
        var place: UInt32 = 0
        for (number, bytes) in zip(written, made) {
            for value in (kinds[number] ?? .whole).values(bytes) {
                place &+= 1
                sum += value * Double(Int32(bitPattern: place &* 0x9E37_79B1)) * 0x1p-31
            }
        }
        return sum
    }
}
