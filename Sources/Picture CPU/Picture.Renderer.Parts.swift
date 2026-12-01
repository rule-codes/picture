#if CPU
    package import Picture

    extension Picture.Renderer {
        /// What a GPU renderer works out of an image that names a part of a picture, which it draws on a sheet of
        /// its own and reads from there.
        package enum Parts {}
    }

    extension Picture.Renderer.Parts {
        /// The most pixels a part's sheet may hold to be drawn on the GPU.
        package static let pixels = 1 << 26

        /// The part an image is drawn from, if the GPU draws and reads it: a part of a picture read bilinearly. Any
        /// other image is left to the renderer in pure Swift.
        package static func part(_ image: Picture.Image) -> (part: Picture.Image.Part, source: Picture.Image.Source)? {
            guard case .drawing(let source) = image.content, image.sampling == .bilinear,
                let part = source.drawing(as: Picture.Image.Part.self), size(part) != nil
            else { return nil }
            return (part, source)
        }

        /// The width and height in pixels of a part's raster, as `Picture.Image.Part.raster(through:)` sizes it,
        /// or nil for a part with no area, a scale that is not positive and finite, or more than `pixels` pixels.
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

        /// How many pixels along each side a part is drawn finer than its sheet and averaged down.
        package static func fine(_ part: Picture.Image.Part) -> Int { Swift.max(Int(clamping: part.samples), 1) }

        /// The map from raster space to an image's own, one unit a pixel of its sheet, given the map from raster
        /// space to the shape's; nil for an image that is not placed by an affine map that can be inverted, or not
        /// transparent beyond its edge.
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
