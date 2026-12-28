#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        enum Work: Hashable {
            case reset(Int)
            case write(at: UInt32, words: [UInt32])
            case dispatch(Swift.String, columns: Int, rows: Int, bases: [UInt32], textures: [SIMD2<Int>?])
            case begin(SIMD2<Int>?, clear: SIMD4<Float>?)
            case draw(Swift.String, vertices: Int, instances: Int, bases: [UInt32], textures: [SIMD2<Int>?], within: SIMD4<Int32>?)
            case end
            case submit
            case read(at: UInt32, words: Int)
            case release(SIMD2<Int>)
        }
    }

    extension Picture.Renderer.WebGPU.Work {
        static func size(_ texture: Shader.WebGPU.Texture) -> SIMD2<Int> { SIMD2(texture.columns, texture.rows) }

        static func words<Value>(_ values: [Value]) -> [UInt32] {
            var words: [UInt32] = []
            var word: UInt32 = 0
            var filled: UInt32 = 0
            for byte in values.withUnsafeBytes({ unsafe Array($0) }) {
                word |= UInt32(byte) << filled
                filled = (filled &+ 8) & 31
                if filled == 0 {
                    words.append(word)
                    word = 0
                }
            }
            return filled == 0 ? words : words + [word]
        }
    }

    extension Picture.Renderer.WebGPU.Context {
        mutating func note(_ one: @autoclosure () -> Picture.Renderer.WebGPU.Work) {
            #if DEBUG
                work?.append(one())
            #endif
        }

        mutating func reset(to place: Int) {
            note(.reset(place))
            heap.reset(to: Ordinal(UInt(clamping: place)))
        }

        mutating func dispatch(_ kernel: Shader.WebGPU.Kernel, _ columns: Int, _ rows: Int, _ bases: [UInt32], _ textures: [Shader.WebGPU.Texture?]) {
            note(.dispatch(kernel.name, columns: columns, rows: rows, bases: bases, textures: textures.map { $0.map(Picture.Renderer.WebGPU.Work.size) }))
            kernel.dispatch(columns: Cardinal(UInt(clamping: columns)), rows: Cardinal(UInt(clamping: rows)), bases: bases, textures: textures)
        }

        mutating func begin(_ texture: Shader.WebGPU.Texture?, clear: SIMD4<Float>?) {
            note(.begin(texture.map(Picture.Renderer.WebGPU.Work.size), clear: clear))
            Shader.WebGPU.Pass.begin(texture, clear: clear)
        }

        mutating func draw(
            _ stage: Shader.WebGPU.Stage,
            vertices: Int,
            instances: Int = 1,
            bases: [UInt32],
            textures: [Shader.WebGPU.Texture?],
            within: SIMD4<Int32>?
        ) {
            note(
                .draw(
                    stage.name,
                    vertices: vertices,
                    instances: instances,
                    bases: bases,
                    textures: textures.map { $0.map(Picture.Renderer.WebGPU.Work.size) },
                    within: within
                )
            )
            stage.draw(vertices: Cardinal(UInt(clamping: vertices)), instances: Cardinal(UInt(clamping: instances)), bases: bases, textures: textures, within: within)
        }

        mutating func end() {
            note(.end)
            Shader.WebGPU.Pass.end()
        }

        mutating func submit() {
            note(.submit)
            Shader.WebGPU.submit()
        }

        mutating func read(at place: UInt32, words: Int, _ landed: @escaping @Sendable ([UInt32]?) -> Void) {
            note(.read(at: place, words: words))
            Shader.WebGPU.read(at: place, words: Cardinal(UInt(clamping: words)), landed)
        }

        mutating func release(_ texture: Shader.WebGPU.Texture) {
            note(.release(Picture.Renderer.WebGPU.Work.size(texture)))
            texture.release()
        }
    }
#endif
