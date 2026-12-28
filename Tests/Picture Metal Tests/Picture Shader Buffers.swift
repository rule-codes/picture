import Shader

extension `Shader Tests` {
    struct Buffers {
        var bytes: [[UInt8]]
        var textures: [Page] = []
    }
}

extension `Shader Tests`.Buffers {
    struct Page {
        var pixels: [SIMD4<Float>]
        var columns: Int
        var rows: Int
    }

    init<each Element: BitwiseCopyable>(_ buffers: repeat [each Element]) {
        bytes = []
        for buffer in repeat each buffers { bytes.append(buffer.withUnsafeBytes { unsafe [UInt8]($0) }) }
    }

    init(_ test: `Metal Tests`.Case, _ numbers: [Int]) {
        bytes = numbers.map { test.arguments[$0] ?? [] }
    }

    mutating func run<Value>(_ body: (Shader.Arguments) -> Value) -> Value {
        let blocks = unsafe (bytes + textures.map { $0.pixels.withUnsafeBytes { unsafe [UInt8]($0) } }).map { bytes in
            let block = UnsafeMutableRawBufferPointer.allocate(byteCount: Swift.max(bytes.count, 16), alignment: 32)
            unsafe block.copyBytes(from: bytes)
            return unsafe block
        }
        defer { for unsafe block in unsafe blocks { unsafe block.deallocate() } }
        let addresses = unsafe blocks.compactMap(\.baseAddress)
        let pages = textures.enumerated().compactMap { number, page in
            unsafe Shader.Texture(.init(addresses[bytes.count + number]), columns: Int32(page.columns), rows: Int32(page.rows))
        }
        let value = unsafe body(.init(addresses, textures: pages))
        for place in bytes.indices { bytes[place] = unsafe [UInt8](blocks[place].prefix(bytes[place].count)) }
        for place in textures.indices {
            textures[place].pixels = unsafe [SIMD4<Float>](blocks[bytes.count + place].bindMemory(to: SIMD4<Float>.self).prefix(textures[place].pixels.count))
        }
        return value
    }

    mutating func drawn<Fragment: Shader.Fragment>(_ fragment: Fragment.Type, columns: Int, rows: Int, _ handed: Shader.Handed = .init()) -> [SIMD4<Float>] {
        run { arguments in
            let fragment = Fragment(arguments)
            return (0..<(columns * rows)).map { fragment.run(at: SIMD2(Float($0 % columns) + 0.5, Float($0 / columns) + 0.5), handed) }
        }
    }

    mutating func corner<Vertex: Shader.Vertex>(_ vertex: Vertex.Type, _ number: UInt32, _ instance: UInt32) -> Shader.Corner {
        run { Vertex($0).run(vertex: number, instance: instance) }
    }

    func values<Element: BitwiseCopyable>(_ number: Int, as _: Element.Type = Element.self) -> [Element] {
        bytes[number].withUnsafeBytes { unsafe [Element]($0.bindMemory(to: Element.self)) }
    }
}
