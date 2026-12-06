import Testing

#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_Metal
    import Picture_Shader
    import Shader
    import Threefry

    extension `Metal Tests` {
        /// A kernel with the memory it is handed and the grid it runs over.
        struct Case {
            var name: String
            var columns: Int
            var rows: Int
            var arguments: [Int: [UInt8]] = [:]
            /// The arguments it writes.
            var written: [Int] = [0]
            /// What each argument holds, by the Swift type it was bound as, which says how near the GPU must come to
            /// Swift in what it writes.
            var kinds: [Int: Element] = [:]
            /// The share of channels allowed further away: only where a point lies on an edge (a kaleidoscope's
            /// mirror, a grain's cell, glass turning from passing to reflecting), so that a last-bit difference, such
            /// as a fused multiply-add makes, sends it to the other side.
            var crossed = 0.0
            var run: (Shader.Arguments, Shader.Grid) -> Void

            init<Kernel: Shader.Kernel>(_ name: String, _ kernel: Kernel.Type, columns: Int, rows: Int) {
                self.name = name
                self.columns = columns
                self.rows = rows
                run = { arguments, grid in kernel.init(arguments).run(over: grid) }
            }
        }
    }

    extension `Metal Tests`.Case {
        /// What a written argument holds. Every channel is held within 2 units in the last place of a half float,
        /// or within 2⁻¹⁰ (about 0.1 % of full scale) where that is wider, as it is near zero, where a fused
        /// multiply-add moves the last bits of a difference: half floats as they are, single floats as that share
        /// of their own place, 8-bit levels within one level, and whole numbers exactly.
        enum Element {
            case half
            case float
            case byte
            case whole

            /// The kind of a Swift type's channels: half floats, single floats, bytes (also packed four to a word,
            /// as encoded pixels are), or whole numbers.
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

            /// The channels of `drawn` further from `wanted` than the bound.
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

            /// A half float's place among all half floats in order, so that two of them are as many units apart
            /// as their places: +0 and −0 are one place, the smallest of each sign two.
            static func half(_ bytes: [UInt8], _ place: Int) -> Int {
                let bits = Int(UInt16(bytes[place]) | UInt16(bytes[place + 1]) << 8)
                return bits & 0x8000 == 0 ? bits : -(bits & 0x7FFF) - 1
            }

            /// `half(_:_:)` of a single float.
            static func single(_ bytes: [UInt8], _ place: Int) -> Int {
                let bits = Int(word(bytes, place))
                return bits & 0x8000_0000 == 0 ? bits : -(bits & 0x7FFF_FFFF) - 1
            }

            /// The half float at a place.
            static func value(_ bytes: [UInt8], _ place: Int) -> Float16 {
                Float16(bitPattern: UInt16(bytes[place]) | UInt16(bytes[place + 1]) << 8)
            }

            /// The 32-bit word at a place.
            static func word(_ bytes: [UInt8], _ place: Int) -> UInt32 {
                (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[place + $1]) << (8 * $1) }
            }

            /// Whether two values are further apart than 2⁻¹⁰; values that are not finite are apart unless equal.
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

        /// What the kernel writes when it is run in Swift.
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
    }

    extension `Metal Tests` {
        /// Kernels compiled from a text, on a physical GPU: a virtual machine's "Apple Paravirtual device" fails
        /// to compile some cases and draws others a channel off, a different case each run (#8).
        struct Compiled {
            let device: any MTLDevice
            let queue: any MTLCommandQueue
            let library: any MTLLibrary

            init?(_ text: String) throws(Failure) {
                guard let device = MTLCreateSystemDefaultDevice(), !device.name.contains("Paravirtual"),
                    let queue = device.makeCommandQueue()
                else { return nil }
                let options = MTLCompileOptions()
                options.mathMode = .relaxed
                self.device = device
                self.queue = queue
                do {
                    library = try device.makeLibrary(source: text, options: options)
                } catch {
                    throw Failure("makeLibrary(source:options:): \(error)")
                }
            }
        }
    }

    extension `Metal Tests`.Compiled {
        /// Why a kernel could not be compiled or run on the GPU.
        struct Failure: Swift.Error, CustomStringConvertible {
            let description: String

            init(_ description: String) {
                self.description = description
            }
        }
    }

    extension `Metal Tests`.Compiled {
        /// What a kernel writes on the GPU, and how long it took there.
        func made(_ test: `Metal Tests`.Case) throws(Failure) -> (bytes: [[UInt8]], seconds: Double) {
            guard let function = library.makeFunction(name: test.name) else { throw Failure("no kernel \(test.name)") }
            let pipeline: any MTLComputePipelineState
            do {
                pipeline = try device.makeComputePipelineState(function: function)
            } catch {
                throw Failure("makeComputePipelineState(function:): \(error)")
            }
            guard let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder() else {
                throw Failure("no command buffer or encoder")
            }
            encoder.setComputePipelineState(pipeline)
            var buffers: [Int: any MTLBuffer] = [:]
            for (number, bytes) in test.arguments {
                guard let buffer = unsafe device.makeBuffer(bytes: bytes, length: bytes.count) else { throw Failure("no buffer \(number)") }
                encoder.setBuffer(buffer, offset: 0, index: number)
                buffers[number] = buffer
            }
            encoder.dispatchThreads(
                MTLSize(width: test.columns, height: test.rows, depth: 1),
                threadsPerThreadgroup: MTLSize(width: 32, height: test.rows > 1 ? 8 : 1, depth: 1)
            )
            encoder.endEncoding()
            commands.commit()
            commands.waitUntilCompleted()
            var made: [[UInt8]] = []
            for number in test.written {
                guard let buffer = buffers[number] else { throw Failure("no buffer \(number) written") }
                made.append(unsafe [UInt8](UnsafeRawBufferPointer(start: buffer.contents(), count: buffer.length)))
            }
            return (made, commands.gpuEndTime - commands.gpuStartTime)
        }
    }

    extension `Metal Tests` {
        @Suite(.serialized)
        struct `Generated kernels` {
            static let text: String = "#include <metal_stdlib>\nusing namespace metal;\n" + Picture.Renderer.Metal.kernels

            @Test(arguments: Cases.names)
            func `A generated kernel gives what it gives in Swift, within 2 half-float units a channel`(name: String) throws {
                guard let compiled = try Compiled(Self.text) else { return }
                let test = Cases.named(name, columns: 250, rows: 130)
                let drawn = try compiled.made(test).bytes
                let wanted = test.swift()
                for (number, (drawn, wanted)) in zip(test.written, zip(drawn, wanted)) {
                    let wrong = (test.kinds[number] ?? .whole).wrong(drawn, wanted)
                    #expect(
                        Double(wrong) <= test.crossed * Double(wanted.count / 2),
                        "\(wrong) channels of \(name) are further from Swift than 2 half-float units"
                    )
                }
                #expect(test.written.contains { drawn[test.written.firstIndex(of: $0)!] != test.arguments[$0] }, "nothing was written")
            }
        }
    }
#endif
