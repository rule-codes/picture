#if CPU
    public import Picture

    extension Picture.Renderer {
        public static var cpu: Self {
            cpu(keeping: Cardinal(CPU.keeping.magnitude))
        }

        public static func cpu(keeping pixels: Cardinal) -> Self {
            cpu(bound: Int(clamping: pixels))
        }

        package static func cpu(_ kept: CPU.Cache, studio: Picture.Studio = .dark) -> Self {
            Self(render: { (picture: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
                var cache = kept
                try CPU.render(picture, into: &raster, kept: &cache, studio: studio)
            })
        }

        static func cpu(bound: Int, studio: Picture.Studio = .dark) -> Self {
            cpu(CPU.Cache(bound: bound), studio: studio)
        }
    }

    extension Picture.Renderer {
        package static let levels: [Float] = {
            func level(_ linear: Float) -> UInt8 {
                Pixel::Pixel.BGRA(linear: linear, green: 0, blue: 0, alpha: 1).red
            }
            return (1...255).map { (target: Int) -> Float in
                var low = Float(0).bitPattern
                var high = Float(1).bitPattern
                while high &- low > 1 {
                    let middle = low &+ (high &- low) / 2
                    if Int(level(Float(bitPattern: middle))) >= target { high = middle } else { low = middle }
                }
                return Float(bitPattern: high)
            }
        }()
    }

    extension Picture.Renderer {
        package static func index(_ operator: W3C.Compositing.Operator) -> Int32 {
            switch `operator` {
            case .clear: 0
            case .copy: 1
            case .destination: 2
            case .sourceOver: 3
            case .destinationOver: 4
            case .sourceIn: 5
            case .destinationIn: 6
            case .sourceOut: 7
            case .destinationOut: 8
            case .sourceAtop: 9
            case .destinationAtop: 10
            case .xor: 11
            case .lighter: 12
            }
        }

        package static func index(_ blend: W3C.Compositing.BlendMode) -> Int32 {
            switch blend {
            case .normal: 0
            case .multiply: 1
            case .screen: 2
            case .overlay: 3
            case .darken: 4
            case .lighten: 5
            case .colorDodge: 6
            case .colorBurn: 7
            case .hardLight: 8
            case .softLight: 9
            case .difference: 10
            case .exclusion: 11
            case .hue: 12
            case .saturation: 13
            case .color: 14
            case .luminosity: 15
            }
        }
    }
#endif
