#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        /// How a pane of glass is drawn.
        enum Slab {}
    }

    extension Picture.Renderer.CPU.Slab {
        /// The box of raster space outside which a pane under a transform draws nothing: its region's, grown by its
        /// shadows' offsets and four times their softness, and a pixel.
        static func bounds(of pane: Picture.Glass.Pane, _ transform: Picture.Transform) -> Picture.Renderer.CPU.Box {
            guard let rectangle = pane.region.boundingBox else { return .empty }
            var reach = 0.0
            for shadow in pane.shadows {
                reach = Swift.max(reach, abs(shadow.offset[0]) + abs(shadow.offset[1]) + 4 * Swift.max(shadow.softness, 0))
            }
            guard reach.isFinite else { return .empty }
            let grown = Picture.Plane.Rectangle(
                llx: .quantized(rectangle.llx.underlying - reach),
                lly: .quantized(rectangle.lly.underlying - reach),
                urx: .quantized(rectangle.urx.underlying + reach),
                ury: .quantized(rectangle.ury.underlying + reach)
            )
            return Picture.Renderer.CPU.Box(grown, transform).expanded(1, 1)
        }
    }

    extension Picture.Renderer.CPU.Slab {
        /// How far from a point of a pane its glass reads, in the pane's units: the largest offset of a passage across
        /// the rim from half a pixel in, where the bend is steepest, to the level middle. Reads nearer the boundary,
        /// which bend further, find the frost's nearest edge pixel.
        static func reach(of pane: Picture.Glass.Pane, scale: Double) -> Double {
            var largest = 0.0
            if case .skin(let bend) = pane.glass.surface { largest = abs(bend) }
            let start = 0.5 / scale
            let steps = 64
            (0...steps).forEach { step in
                let inward = start + (Swift.max(pane.rim, start) - start) * Double(step) / Double(steps)
                let normal = pane.normal(for: .init(distance: -inward, gradient: Vector([1, 0])))
                let index = pane.glass.body?.index(at: Picture.Renderer.CPU.Spectra.range.lowerBound) ?? .vacuum
                let length = Self.offset(height: pane.height(at: inward), distance: pane.distance, normal: normal, index: index)
                if length.isFinite { largest = Swift.max(largest, 2 * length) }
            }
            return largest
        }

        static func offset(height: Double, distance: Double, normal: Vector<3, Double>, index: Refraction.Index<Double>) -> Double {
            let sight = Vector<3, Double>([0, 0, -1])
            let inside = Refraction.Interface(from: .vacuum, into: Swift.max(index, .vacuum)).refracted(sight, at: normal).transmission ?? sight
            let run = height / Swift.max(-inside[2], 1e-6)
            let out = Refraction.Interface(from: Swift.max(index, .vacuum), into: .vacuum).refracted(inside, at: Vector([0, 0, 1])).value
            let beyond = Swift.max(distance, 0) / Swift.max(-out[2], 1e-6)
            let across = inside[0] * run + out[0] * beyond
            let along = inside[1] * run + out[1] * beyond
            return (across * across + along * along).squareRoot()
        }

        /// A region equal to the given one that shares no storage with it, so that the threads that each sample a
        /// copy of their own do not contend for the count of one shared array.
        static func unshared(_ region: Picture.Plane.Region) -> Picture.Plane.Region {
            guard case .union(let regions, let radius) = region else { return region }
            var copies: [Picture.Plane.Region] = []
            copies.reserveCapacity(regions.count)
            for part in regions { copies.append(unshared(part)) }
            return .union(copies, radius: radius)
        }
    }
#endif
