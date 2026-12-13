#if CPU
    package import Picture

    extension Picture.Renderer {
        package enum CPU {}
    }

    extension Picture.Renderer.CPU {
        package static let edition = 14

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

        static let shares: [Float] = (0...4097).map { 1 / Float($0) }

        @inline(__always)
        static func share(of count: Int) -> Float {
            count >= 0 && count < shares.count ? shares[count] : 1 / Float(count)
        }

        @inline(__always)
        static func components(_ pixel: Picture.Pixel) -> SIMD4<Float> {
            SIMD4(pixel.color.red, pixel.color.green, pixel.color.blue, pixel.alpha)
        }

        @inline(__always)
        static func mean(_ sum: SIMD4<Float>, of count: Int) -> Picture.Pixel {
            let mean = sum * share(of: count)
            return Picture.Pixel(color: .init(red: mean[0], green: mean[1], blue: mean[2]), alpha: mean[3])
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
            let picture = copy picture
            try keep(picture, under: studio, in: &kept)
            let held = kept
            let resolved = try kept.resolved(picture, under: studio) { (key: Cache.Key) throws(Picture.Renderer.Error) in
                try key.source.raster(through: Picture.Renderer.cpu(held, studio: key.studio))
            }
            var canvas = Canvas(raster)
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
