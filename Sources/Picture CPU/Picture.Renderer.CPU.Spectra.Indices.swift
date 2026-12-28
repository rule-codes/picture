#if CPU
    import Color
    import Picture
    import Refraction

    extension Picture.Renderer.CPU.Spectra {
        struct Indices {
            let own: Refraction.Index<Double>
            let short: Refraction.Index<Double>
            let long: Refraction.Index<Double>
            let dispersive: Bool

            let indices: [Refraction.Index<Double>]
            let starts: [Int]

            init(_ body: Picture.Glass.Body) {
                self.own = body.index
                self.dispersive = body.medium.isDispersive
                self.short = body.index(at: Picture.Renderer.CPU.Spectra.shortest)
                self.long = body.index(at: Picture.Renderer.CPU.Spectra.longest)
                var indices: [Refraction.Index<Double>] = []
                var starts: [Int] = []
                if dispersive {
                    starts.reserveCapacity(Picture.Renderer.CPU.Spectra.table.count)
                    indices.reserveCapacity(Picture.Renderer.CPU.Spectra.table.reduce(0) { $0 &+ $1.wavelengths.count })
                    for spectrum in Picture.Renderer.CPU.Spectra.table {
                        starts.append(indices.count)
                        for wavelength in spectrum.wavelengths { indices.append(body.index(at: Refraction.Wavelength(nanometres: wavelength))) }
                    }
                }
                self.indices = indices
                self.starts = starts
            }
        }
    }
#endif
