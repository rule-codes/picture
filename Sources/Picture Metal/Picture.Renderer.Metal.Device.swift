#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Shader
    import Shader_Metal

    extension Picture.Renderer.Metal {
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
        static let lanes = 8

        var device: any MTLDevice { library.device }

        var queues: [any MTLCommandQueue] { library.queues }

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

        static let shared: Picture.Renderer.Metal.Device? = Picture.Renderer.Metal.Device()

        static var layout: Bool {
            guard MemoryLayout<Picture.Pixel>.size == 16, MemoryLayout<Picture.Pixel>.stride == 16 else { return false }
            let pixel = Picture.Pixel(color: .init(red: 1, green: 2, blue: 3), alpha: 4)
            return withUnsafeBytes(of: pixel) { bytes in
                (0..<4).map { unsafe bytes.load(fromByteOffset: $0 * 4, as: Float.self) } == [1, 2, 3, 4]
            }
        }
    }
#endif
