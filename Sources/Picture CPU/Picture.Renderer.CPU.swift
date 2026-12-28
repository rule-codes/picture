#if CPU
    package import Picture

    extension Picture.Renderer {
        package enum CPU {}
    }

    extension Picture.Renderer.CPU {
        package static let edition = 15

        package static let tolerance: Double = 0.1

        package static let limit: Int = 1 << 26

        package static let keeping: Int = 1 << 25

        package static func stretch(_ transform: Picture.Transform) -> Double {
            let a = transform[0, 0]
            let b = transform[0, 1]
            let c = transform[1, 0]
            let d = transform[1, 1]
            return (a * a + b * b + c * c + d * d).squareRoot()
        }

        static func point(_ transform: Picture.Transform, _ x: Double, _ y: Double) -> Picture.Plane.Point<2> {
            let point = transform.applied(to: Vector([x, y]))
            return Picture.Plane.Point<2>([point[0], point[1]])
        }

        @inline(__always)
        static func components(_ pixel: Picture.Pixel) -> SIMD4<Float> {
            SIMD4(pixel.color.red, pixel.color.green, pixel.color.blue, pixel.alpha)
        }

        @inline(__always)
        static func mean(_ sum: SIMD4<Float>, of count: Int) -> Picture.Pixel {
            let mean = sum * (1 / Float(count))
            return Picture.Pixel(color: .init(red: mean.x, green: mean.y, blue: mean.z), alpha: mean.w)
        }

        package static func limited(_ old: Picture.Pixel, _ new: Picture.Pixel, _ share: Float?) -> Picture.Pixel {
            guard let share, share != 1 else { return new }
            return old.interpolated(to: new, at: share)
        }
    }

    extension Picture.Renderer.CPU {
        package static func render(
            _ picture: borrowing Picture,
            into raster: inout Raster<Picture.Pixel>,
            kept: inout Cache,
            studio: Picture.Studio = .dark
        ) throws(Picture.Renderer.Error) {
            let reach = Cardinal(Box.reach.magnitude)
            guard raster.width <= reach, raster.height <= reach else { throw .unsupported }
            let picture = copy picture
            try keep(picture, under: studio, in: &kept)
            let held = kept
            let resolved = try kept.resolved(picture, under: studio) { (key: Cache.Key) throws(Picture.Renderer.Error) in
                try key.source.raster(through: Picture.Renderer.cpu(held, studio: key.studio))
            }
            var canvas = try Canvas(raster)
            try canvas.draw(resolved, State(transform: .identity, mask: nil, studio: studio))
            raster = canvas.raster
        }

        package static func keep(
            _ picture: Picture,
            under studio: Picture.Studio,
            in kept: inout Cache,
            leaving: (Picture.Image) -> Bool = { _ in false }
        ) throws(Picture.Renderer.Error) {
            for key in kept.missing(picture, under: studio, leaving: leaving) where !kept.holds(key) {
                for inner in key.source.pictures {
                    try keep(inner, under: key.studio, in: &kept)
                }
                kept.keep(try key.source.raster(through: Picture.Renderer.cpu(kept, studio: key.studio)), for: key)
            }
        }
    }
#endif
