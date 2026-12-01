#if Drawing
    public import Interface_Macro
    public import Picture

    extension Picture {
        /// Drawing as something asked for: "draw this picture, give me the frame". Whoever answers owns what is
        /// kept between pictures (buffers, sheets, images), so a run of pictures drawn through one answer shares
        /// it, and the one who asks holds none of it: not even what making a picture keeps for the next, since the
        /// answer makes the picture too, in one turn of its owner. `Picture.Drawing.cpu` answers in pure Swift,
        /// `Picture.Drawing.metal` on the GPU, and a test answers with a value it made itself.
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Drawing: Drawing.Interface, Sendable {
            public protocol Interface {
                /// A picture made with what the pictures made before it left, one making at a time.
                func make(_ making: Picture.Making) async throws(Typesetting.Error) -> Picture

                /// A picture drawn over a background of `width` by `height` pixels, its pixels in the form asked
                /// for.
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
        /// Drawing answered by a renderer, each picture alone on a thread of its own: only what making a picture
        /// keeps is kept from one picture to the next.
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
