#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Shader
    import Shader_Metal

    extension Picture.Renderer.Metal {
        /// The GPU, its queues and the compiled kernels, made once and read by every context. Pictures drawn one
        /// after another take queues in turn, so that the GPU works on several at once: the commands of one queue
        /// run one after another, and a picture's many small passes leave most of the GPU idle.
        struct Device: Sendable {
            let library: Shader.Metal.Library
            let paint: Shader.Metal.Kernel
            let composite: Shader.Metal.Kernel
            let copy: Shader.Metal.Kernel
            let chain: Shader.Metal.Kernel
            let threshold: Shader.Metal.Kernel
            let grain: Shader.Metal.Kernel
            let displacement: Shader.Metal.Kernel
            let displaced: Shader.Metal.Kernel
            let stamp: Shader.Metal.Kernel
            let shrink: Shader.Metal.Kernel
            let grow: Shader.Metal.Kernel
            let cover: Shader.Metal.Kernel
            let encode: Shader.Metal.Kernel
            let gradients: Shader.Metal.Kernel
            let present: Shader.Metal.Kernel
            let flood: Shader.Metal.Kernel
            let pictured: Shader.Metal.Kernel
            let placed: Shader.Metal.Kernel
            let folding: Shader.Metal.Kernel
            let resolve: Shader.Metal.Kernel
            let staged: Shader.Metal.Kernel
            let silhouette: Shader.Metal.Kernel
            let columns: Shader.Metal.Kernel
            let rows: Shader.Metal.Kernel
            let shadowed: Shader.Metal.Kernel
            let frosted: Shader.Metal.Kernel
            let glazed: Shader.Metal.Kernel
            let lit: Shader.Metal.Kernel
            let paneShadowed: Shader.Metal.Kernel
            let paneGlazed: Shader.Metal.Kernel
            let projected: Shader.Metal.Kernel
            let warped: Shader.Metal.Kernel

            /// The least linear light of each sRGB level from 1 to 255, as `Pixel.BGRA` levels it.
            let bounds: [Float] = Picture.Renderer.levels

            init?() {
                guard Self.layout,
                    let library = Shader.Metal.Library(
                        source: "#include <metal_stdlib>\nusing namespace metal;\n" + Picture.Renderer.Metal.kernels,
                        names: Self.names,
                        lanes: Cardinal(UInt(Self.lanes))
                    )
                else { return nil }
                func kernel(_ name: String) -> Shader.Metal.Kernel? { library.kernels[name] }
                guard
                    let paint = kernel("paint"),
                    let composite = kernel("composite"),
                    let copy = kernel("copy"),
                    let chain = kernel("chain"),
                    let threshold = kernel("threshold"),
                    let grain = kernel("grain"),
                    let displacement = kernel("displacement"),
                    let displaced = kernel("displaced"),
                    let stamp = kernel("stamp"),
                    let shrink = kernel("shrink"),
                    let grow = kernel("grow"),
                    let cover = kernel("cover"),
                    let encode = kernel("encode"),
                    let gradients = kernel("gradients"),
                    let present = kernel("present"),
                    let flood = kernel("flood"),
                    let pictured = kernel("pictured"),
                    let placed = kernel("placed"),
                    let folding = kernel("folding"),
                    let resolve = kernel("resolve"),
                    let staged = kernel("staged"),
                    let silhouette = kernel("silhouette"),
                    let columns = kernel("columns"),
                    let rows = kernel("rows"),
                    let shadowed = kernel("shadowed"),
                    let frosted = kernel("frosted"),
                    let glazed = kernel("glazed"),
                    let lit = kernel("lit"),
                    let paneShadowed = kernel("paneShadowed"),
                    let paneGlazed = kernel("paneGlazed"),
                    let projected = kernel("projected"),
                    let warped = kernel("warped")
                else { return nil }
                self.library = library
                self.paint = paint
                self.composite = composite
                self.copy = copy
                self.chain = chain
                self.threshold = threshold
                self.grain = grain
                self.displacement = displacement
                self.displaced = displaced
                self.stamp = stamp
                self.shrink = shrink
                self.grow = grow
                self.cover = cover
                self.encode = encode
                self.gradients = gradients
                self.present = present
                self.flood = flood
                self.pictured = pictured
                self.placed = placed
                self.folding = folding
                self.resolve = resolve
                self.staged = staged
                self.silhouette = silhouette
                self.columns = columns
                self.rows = rows
                self.shadowed = shadowed
                self.frosted = frosted
                self.glazed = glazed
                self.lit = lit
                self.paneShadowed = paneShadowed
                self.paneGlazed = paneGlazed
                self.projected = projected
                self.warped = warped
            }
        }
    }

    extension Picture.Renderer.Metal.Device {
        /// How many queues pictures drawn one after another take in turn.
        static let lanes = 8

        /// The GPU the kernels run on.
        var device: any MTLDevice { library.device }

        /// The queues pictures drawn one after another take in turn.
        var queues: [any MTLCommandQueue] { library.queues }

        /// The kernels of `Picture.Renderer.Metal.kernels`, by name.
        static let names = [
            "paint",
            "composite",
            "copy",
            "chain",
            "threshold",
            "grain",
            "displacement",
            "displaced",
            "stamp",
            "shrink",
            "grow",
            "cover",
            "encode",
            "gradients",
            "present",
            "flood",
            "pictured",
            "placed",
            "folding",
            "resolve",
            "staged",
            "silhouette",
            "columns",
            "rows",
            "shadowed",
            "frosted",
            "glazed",
            "lit",
            "paneShadowed",
            "paneGlazed",
            "projected",
            "warped",
        ]

        /// The one device of the process, or nil where Metal has no GPU or the kernels do not compile.
        static let shared: Picture.Renderer.Metal.Device? = Picture.Renderer.Metal.Device()

        /// Whether a working pixel is four floats in the order red, green, blue, alpha, as the kernels read a
        /// `float4`: the renderer copies pixels to and from the GPU as they lie in memory.
        static var layout: Bool {
            guard MemoryLayout<Picture.Pixel>.size == 16, MemoryLayout<Picture.Pixel>.stride == 16 else { return false }
            let pixel = Picture.Pixel(color: .init(red: 1, green: 2, blue: 3), alpha: 4)
            return withUnsafeBytes(of: pixel) { bytes in
                (0..<4).map { unsafe bytes.load(fromByteOffset: $0 * 4, as: Float.self) } == [1, 2, 3, 4]
            }
        }
    }
#endif
