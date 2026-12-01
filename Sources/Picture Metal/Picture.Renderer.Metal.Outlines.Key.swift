#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        /// What decides an outline: the path, and for a fill its transform and rule, for a stroke its pen and the
        /// tolerance it is flattened to. What decides a shape's edges adds the transform and the reach of raster space
        /// they are cut to.
        /// Its hash is worked out once, when it is made, from the path's own hash, and compared first.
        struct Key: Hashable, Sendable {
            let hash: Int
            let path: Picture.Plane.Path
            let transform: Picture.Transform?
            let evenOdd: Bool
            let pen: Picture.Plane.Path.Stroke?
            let tolerance: Double
            let reach: Picture.Renderer.CPU.Box?

            init(
                path: Picture.Plane.Path,
                hashed: Int,
                transform: Picture.Transform?,
                evenOdd: Bool,
                pen: Picture.Plane.Path.Stroke?,
                tolerance: Double,
                reach: Picture.Renderer.CPU.Box? = nil
            ) {
                var hasher = Hasher()
                hasher.combine(hashed)
                hasher.combine(transform)
                hasher.combine(evenOdd)
                hasher.combine(pen)
                hasher.combine(tolerance)
                hasher.combine(reach.map { [$0.left, $0.top, $0.right, $0.bottom] })
                self.hash = hasher.finalize()
                self.path = path
                self.transform = transform
                self.evenOdd = evenOdd
                self.pen = pen
                self.tolerance = tolerance
                self.reach = reach
            }
        }
    }

    extension Picture.Renderer.Metal.Outlines.Key {
        /// Whether two keys are the same: their hash, then the path bit for bit, then the rest. A path is compared
        /// point by point in place; one the same only under `==` (a zero of the other sign) is a different key.
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.hash == rhs.hash && Self.same(lhs.path, rhs.path) && lhs.transform == rhs.transform
                && lhs.evenOdd == rhs.evenOdd && lhs.pen == rhs.pen && lhs.tolerance.bitPattern == rhs.tolerance.bitPattern
                && lhs.reach == rhs.reach
        }

        /// Whether two paths have the same subpaths and segments, every coordinate bit for bit; an arc is compared
        /// by `==`.
        static func same(_ lhs: Picture.Plane.Path, _ rhs: Picture.Plane.Path) -> Bool {
            guard lhs.subpaths.count == rhs.subpaths.count else { return false }
            for (left, right) in zip(lhs.subpaths, rhs.subpaths) {
                guard left.isClosed == right.isClosed, left.segments.count == right.segments.count,
                    same(left.startPoint, right.startPoint)
                else { return false }
                for (a, b) in zip(left.segments, right.segments) {
                    switch (a, b) {
                    case (.line(let a), .line(let b)):
                        guard same(a.start, b.start), same(a.end, b.end) else { return false }

                    case (.bezier(let a), .bezier(let b)):
                        guard a.controlPoints.count == b.controlPoints.count else { return false }
                        for (p, q) in zip(a.controlPoints, b.controlPoints) where !same(p, q) { return false }

                    case (.arc, .arc), (.ellipticalArc, .ellipticalArc):
                        guard a == b else { return false }

                    default:
                        return false
                    }
                }
            }
            return true
        }

        static func same(_ lhs: Picture.Plane.Point<2>, _ rhs: Picture.Plane.Point<2>) -> Bool {
            lhs[0].bitPattern == rhs[0].bitPattern && lhs[1].bitPattern == rhs[1].bitPattern
        }

        /// The hash worked out when the key was made.
        func hash(into hasher: inout Hasher) {
            hasher.combine(hash)
        }
    }
#endif
