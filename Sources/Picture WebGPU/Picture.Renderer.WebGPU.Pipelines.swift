#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        /// The kernels pictures have been drawn with so far. A kernel is handed to the page to compile when a
        /// picture first uses it, and the page compiles it without the module waiting: compiling all of Picture
        /// Shader's kernels takes many seconds, and a picture uses few.
        struct Pipelines {
            var made: [Swift.String: Shader.WebGPU.Kernel] = [:]
            var drawn: [Drawing: Shader.WebGPU.Stage] = [:]
        }
    }

    extension Picture.Renderer.WebGPU.Pipelines {
        /// What makes a stage: its two entries by their names, the format of what it draws into, nil for the
        /// page's canvas, and how a drawn colour meets the one already there.
        struct Drawing: Hashable {
            var vertex: Swift.String
            var fragment: Swift.String
            var format: Shader.WebGPU.Texture.Format? = .rgba16float
            var blend: Shader.WebGPU.Blend = .replace
        }

        /// The kernel of a name, handed to the page to compile where no picture has used it yet.
        mutating func kernel(_ name: Swift.String) throws(Picture.Renderer.Error) -> Shader.WebGPU.Kernel {
            if let kernel = made[name] { return kernel }
            guard let text = Picture.Renderer.WebGPU.kernels[name] else {
                throw .device(.init("Picture.Renderer.WebGPU.kernels[\(name)]"))
            }
            let kernel = Shader.WebGPU.Kernel(name: name, text: text)
            made[name] = kernel
            return kernel
        }

        /// The stage of a vertex and a fragment entry that draws into a format with a blend, handed to the page to
        /// compile where no picture has used it yet.
        mutating func stage(_ drawing: Drawing) throws(Picture.Renderer.Error) -> Shader.WebGPU.Stage {
            if let stage = drawn[drawing] { return stage }
            let vertex = "vertex_" + drawing.vertex
            let fragment = "fragment_" + drawing.fragment
            guard let first = Picture.Renderer.WebGPU.kernels[vertex], let second = Picture.Renderer.WebGPU.kernels[fragment] else {
                throw .device(.init("Picture.Renderer.WebGPU.kernels[\(vertex), \(fragment)]"))
            }
            let stage = Shader.WebGPU.Stage(vertex: vertex, text: first, fragment: fragment, text: second, format: drawing.format, blend: drawing.blend)
            drawn[drawing] = stage
            return stage
        }

        /// The names of the kernels handed to the page so far.
        var names: [Swift.String] { made.keys.sorted() }
    }
#endif
