#if Drawing
    public import Interface
    public import Picture

    extension Picture {
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Drawing: Drawing.Interface, Sendable {
            public protocol Interface {
                func make(_ making: Picture.Making) async throws(Typesetting.Error) -> Picture

                func draw(
                    _ picture: Picture,
                    width: Cardinal,
                    height: Cardinal,
                    over background: Picture.Pixel,
                    as form: Picture.Drawing.Form
                ) async throws(Picture.Renderer.Error) -> Picture.Drawing.Frame
            }
        }
    }

    extension Picture.Drawing {
        public static var absent: Self {
            Self(
                make: { input throws(Typesetting.Error) in try input.making.picture(Picture.Kept()) },
                draw: { _ throws(Picture.Renderer.Error) in throw .absent }
            )
        }

        public init(_ renderer: Picture.Renderer) {
            let owner = Owner()
            self.init(
                make: { input throws(Typesetting.Error) in try await owner.make(input.making) },
                draw: { input throws(Picture.Renderer.Error) in
                    try await Self.drawn(input.picture, width: input.width, height: input.height, over: input.background, as: input.form, through: renderer)
                }
            )
        }

        @concurrent
        static func drawn(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            as form: Form,
            through renderer: Picture.Renderer
        ) async throws(Picture.Renderer.Error) -> Frame {
            var raster = Raster<Picture.Pixel>(width: width, height: height, repeating: background)
            switch form {
            case .working:
                try renderer.render(picture, into: &raster)
                return Frame(pixels: .working(raster))

            case .encoded:
                return Frame(pixels: .encoded(try renderer.encoded(picture, over: raster)))
            }
        }
    }
#endif
