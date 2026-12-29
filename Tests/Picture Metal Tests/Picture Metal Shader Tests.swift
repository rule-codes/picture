import Testing

#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_Metal
    import Picture_Shader
    import Shader
    import Threefry

    extension `Metal Tests` {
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
        struct Failure: Swift.Error, CustomStringConvertible {
            let description: String

            init(_ description: String) {
                self.description = description
            }
        }
    }

    extension `Metal Tests`.Compiled {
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
