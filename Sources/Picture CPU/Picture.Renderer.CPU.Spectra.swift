#if CPU
    import Color_Standard
    import Picture
    import Refraction

    extension Picture.Renderer.CPU {
        /// How a renderer gathers light a dispersive glass parts: the picture read at as many wavelengths as the
        /// colours part by pixels, and those reads gathered by the spectrum's weights.
        enum Spectra {}
    }

    extension Picture.Renderer.CPU.Spectra {
        /// The most wavelengths one point is read at.
        static let limit: Cardinal = 32

        /// The spectra of every count up to the limit, made once.
        static let table: [Color_Standard::Color.Spectrum] = (0...limit.rawValue).map { count in
            Color_Standard::Color.Spectrum(
                sampling: range.lowerBound.nanometres...range.upperBound.nanometres,
                count: Cardinal(count),
                observer: .analytic
            )
        }

        /// The visible range sampled, 400 to 700 nanometres.
        static let range: ClosedRange<Refraction.Wavelength<Double>> =
            Refraction.Wavelength(nanometres: 400)...Refraction.Wavelength(nanometres: 700)

        /// How many wavelengths a bend that parts the shortest and the longest wavelength by `spread` pixels needs
        /// so that neighbouring wavelengths land within about a pixel of each other: one where the colours do not
        /// part, and at most `limit`.
        static func count(for spread: Double) -> Cardinal {
            guard spread.isFinite, spread > 0.25 else { return spread.isFinite ? .one : limit }
            return Swift.min(Swift.max(Cardinal(UInt(spread.rounded(.up))) + 2, 3), limit)
        }
    }

    extension Picture.Renderer.CPU.Spectra {
        /// One read taken as the reads of red, green and blue that the law of a body's pixel gathers: each colour
        /// from its own read and alpha the mean of the three alphas, which rounding can move off the one alpha.
        static func joined(_ read: Picture.Pixel) -> Picture.Pixel {
            Picture.Pixel(color: read.color, alpha: (read.alpha + read.alpha + read.alpha) / 3)
        }
    }

    extension Picture.Renderer.CPU.Spectra {
        /// The picture as a dispersive refraction shows it at a point: `read` gives where light of an index reads, in
        /// raster space, and `sample` the picture there. Where the shortest and the longest visible wavelengths read
        /// less than a quarter of a pixel apart, the point is read once at the glass's own index; otherwise at
        /// `count(for:)` wavelengths, so neighbouring wavelengths land about a pixel apart and
        /// a bright edge fans into a smooth rainbow, each read added by the spectrum's weights as it is made.
        static func pixel(
            _ indices: Indices,
            read: (_ index: Refraction.Index<Double>) -> (x: Double, y: Double),
            sample: (_ x: Double, _ y: Double) -> Picture.Pixel
        ) -> Picture.Pixel {
            let own = read(indices.own)
            guard indices.dispersive else { return sample(own.x, own.y) }
            let short = read(indices.short)
            let long = read(indices.long)
            let spread = ((short.x - long.x) * (short.x - long.x) + (short.y - long.y) * (short.y - long.y)).squareRoot()
            let count = Int(bitPattern: count(for: spread))
            guard count > 1 else { return sample(own.x, own.y) }
            let spectrum = table[count]
            let start = indices.starts[count]
            var red: Float = 0
            var green: Float = 0
            var blue: Float = 0
            var alpha: Float = 0
            var number = 0
            let wavelengths = spectrum.wavelengths.count
            while number < wavelengths {
                let place = read(indices.indices[start + number])
                let pixel = sample(place.x, place.y)
                let weight = spectrum.weights[number]
                red += Float(weight.red) * pixel.color.red
                green += Float(weight.green) * pixel.color.green
                blue += Float(weight.blue) * pixel.color.blue
                alpha += pixel.alpha
                number += 1
            }
            return Picture.Pixel(color: .init(red: red, green: green, blue: blue), alpha: alpha / Float(wavelengths))
        }
    }

    extension Picture.Renderer.CPU.Spectra {
        static func traced(
            _ indices: Indices,
            at point: (x: Double, y: Double),
            trace: (_ index: Refraction.Index<Double>) -> Picture.Renderer.CPU.Gather,
            placed: (_ gather: Picture.Renderer.CPU.Gather, _ place: (x: Double, y: Double)) -> Picture.Pixel
        ) -> Picture.Pixel {
            let own = trace(indices.own)
            guard indices.dispersive, let read = own.place, indices.own.value > 1 else { return own.pixel }
            let moved = ((read.x - point.x) * (read.x - point.x) + (read.y - point.y) * (read.y - point.y)).squareRoot()
            let parting = (indices.short.value - indices.long.value) / (indices.own.value - 1)
            guard moved * parting >= 0.25 else { return own.pixel }
            let short = trace(indices.short)
            let long = trace(indices.long)
            guard let a = short.place, let b = long.place else { return own.pixel }
            let spread = ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot()
            let count = Int(bitPattern: count(for: spread))
            guard count > 1 else { return own.pixel }
            let spectrum = table[count]
            let start = indices.starts[count]
            var red: Float = 0
            var green: Float = 0
            var blue: Float = 0
            var alpha: Float = 0
            var number = 0
            let wavelengths = spectrum.wavelengths.count
            let agreeing = Self.agreeing(own, short, long)
            let n0 = indices.short.value
            let n1 = indices.own.value
            let n2 = indices.long.value
            let p0 = a
            let p1 = read
            let p2 = b
            while number < wavelengths {
                let index = indices.indices[start + number]
                let pixel: Picture.Pixel
                if agreeing {
                    let n = index.value
                    let l0 = (n - n1) * (n - n2) / ((n0 - n1) * (n0 - n2))
                    let l1 = (n - n0) * (n - n2) / ((n1 - n0) * (n1 - n2))
                    let l2 = (n - n0) * (n - n1) / ((n2 - n0) * (n2 - n1))
                    pixel = placed(own, (l0 * p0.x + l1 * p1.x + l2 * p2.x, l0 * p0.y + l1 * p1.y + l2 * p2.y))
                } else {
                    pixel = trace(index).pixel
                }
                let weight = spectrum.weights[number]
                red += Float(weight.red) * pixel.color.red
                green += Float(weight.green) * pixel.color.green
                blue += Float(weight.blue) * pixel.color.blue
                alpha += pixel.alpha
                number += 1
            }
            return Picture.Pixel(color: .init(red: red, green: green, blue: blue), alpha: alpha / Float(wavelengths))
        }
    }

    extension Picture.Renderer.CPU.Spectra {
        static func agreeing(_ own: Picture.Renderer.CPU.Gather, _ short: Picture.Renderer.CPU.Gather, _ long: Picture.Renderer.CPU.Gather) -> Bool {
            guard let a = own.main, let b = short.main, let c = long.main else { return false }
            guard own.leaves == short.leaves, own.leaves == long.leaves else { return false }
            guard a.leaf.depth == b.leaf.depth, a.leaf.depth == c.leaf.depth else { return false }
            let strongest = Swift.max(own.strongest, short.strongest, long.strongest)
            guard strongest > 0 else { return false }
            guard Swift.abs(short.strongest - own.strongest) <= 0.05 * strongest, Swift.abs(long.strongest - own.strongest) <= 0.05 * strongest else { return false }
            guard Self.cosine(a.leaf.direction, b.leaf.direction) > 0.995, Self.cosine(a.leaf.direction, c.leaf.direction) > 0.995 else { return false }
            guard let p = own.place, let s = short.place, let l = long.place else { return false }
            let across = (l.x - s.x, l.y - s.y)
            let length = (across.0 * across.0 + across.1 * across.1).squareRoot()
            let offset = (p.x - s.x, p.y - s.y)
            let along = length > 0 ? (offset.0 * across.0 + offset.1 * across.1) / length : 0
            let aside = length > 0 ? Swift.abs(offset.0 * across.1 - offset.1 * across.0) / length : (offset.0 * offset.0 + offset.1 * offset.1).squareRoot()
            return along >= -0.5 && along <= length + 0.5 && aside <= 0.25 * length + 0.5
        }

        static func cosine(_ a: Vector<3, Double>, _ b: Vector<3, Double>) -> Double {
            let dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
            let lengths = (a[0] * a[0] + a[1] * a[1] + a[2] * a[2]).squareRoot() * (b[0] * b[0] + b[1] * b[1] + b[2] * b[2]).squareRoot()
            return lengths > 0 ? dot / lengths : 0
        }
    }
#endif
