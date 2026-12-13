#if CPU
    package import Picture

    extension Picture.Renderer {
        package enum Parts {}
    }

    extension Picture.Renderer.Parts {
        package static let pixels = 1 << 26

        package static func part(_ image: Picture.Image) -> (part: Picture.Image.Part, source: Picture.Image.Source)? {
            guard case .drawing(let source) = image.content, image.sampling == .bilinear,
                let part = source.drawing(as: Picture.Image.Part.self), size(part) != nil
            else { return nil }
            return (part, source)
        }

        package static func size(_ part: Picture.Image.Part) -> (width: Int, height: Int)? {
            let across = (part.rectangle.urx.underlying - part.rectangle.llx.underlying) * part.scale
            let down = (part.rectangle.ury.underlying - part.rectangle.lly.underlying) * part.scale
            guard part.scale > 0, part.scale.isFinite, across > 0, down > 0, across.isFinite, down.isFinite, across < 32768.0, down < 32768.0 else { return nil }
            let width = Int(across.rounded(.up))
            let height = Int(down.rounded(.up))
            let fine = fine(part)
            guard fine <= 64, width * height * fine * fine <= pixels else { return nil }
            return (width, height)
        }

        package static func fine(_ part: Picture.Image.Part) -> Int { Swift.max(Int(clamping: part.samples), 1) }

        package static func back(_ image: Picture.Image, _ inverse: Picture.Transform) -> Picture.Transform? {
            guard image.edge == .constant(.transparent), image.placement[2, 0] == 0, image.placement[2, 1] == 0, image.placement[2, 2] == 1 else { return nil }
            let placement = Picture.Transform(rows: [
                [image.placement[0, 0], image.placement[0, 1], image.placement[0, 2]],
                [image.placement[1, 0], image.placement[1, 1], image.placement[1, 2]],
            ])
            do throws(Matrix<2, 3, Double>.Error) {
                return try placement.inverted().multiplied(by: inverse)
            } catch {
                return nil
            }
        }
    }
#endif
