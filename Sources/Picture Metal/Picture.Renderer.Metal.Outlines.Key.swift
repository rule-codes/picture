#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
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
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.hash == rhs.hash && Self.same(lhs.path, rhs.path) && lhs.transform == rhs.transform
                && lhs.evenOdd == rhs.evenOdd && lhs.pen == rhs.pen && lhs.tolerance.bitPattern == rhs.tolerance.bitPattern
                && lhs.reach == rhs.reach
        }

        static func same(_ lhs: Picture.Plane.Path, _ rhs: Picture.Plane.Path) -> Bool {
            guard lhs.subpaths.count == rhs.subpaths.count else { return false }
            for (left, right) in zip(lhs.subpaths, rhs.subpaths) {
                guard left.isClosed == right.isClosed, left.segments.count == right.segments.count,
                    same(left.start, right.start)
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

        func hash(into hasher: inout Hasher) {
            hasher.combine(hash)
        }
    }
#endif
