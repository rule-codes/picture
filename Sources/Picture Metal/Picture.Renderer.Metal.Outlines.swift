#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// The flattened outlines of shapes, kept from one picture to the next so that a shape a film describes again
        /// for every frame is flattened once: a fill's rings in raster space by its path and transform, and a stroke's
        /// pieces in shape space by its path, pen and the scale of its transform, so that they are kept while the
        /// transform moves, turns or zooms within a quarter of an octave. It keeps the outlines made or asked for in
        /// the last two spans of `bound` new ones, in one table that belongs to the one task that draws through its
        /// context: the shapes' coverages, worked out side by side, are handed what it holds and give back what they
        /// made.
        struct Outlines {
            var kept: __CacheSpans<Key, Outline>

            init(bound: Int = 1 << 13) {
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound, 1))))
            }
        }
    }

    extension Picture.Renderer.Metal.Outlines {
        /// Closed rings of points, each ring's last point joined back to its first.
        typealias Rings = Picture.Renderer.Edges.Rings

        /// The outline kept under a key, which is thereby asked for in the current span.
        mutating func found(_ key: Key?) -> Outline? {
            key.flatMap { kept.value(for: $0) }
        }

        /// A number that tells most paths apart, made from a few of a path's points and not all of them: a key is
        /// hashed from it, and compared by every point.
        static func fingerprint(_ path: Picture.Plane.Path) -> Int {
            var hasher = Hasher()
            let subpaths = path.subpaths
            hasher.combine(subpaths.count)
            let stride = Swift.max(subpaths.count / 16, 1)
            var place = 0
            while place < subpaths.count {
                let subpath = subpaths[place]
                let segments = subpath.segments
                hasher.combine(segments.count)
                hasher.combine(subpath.isClosed)
                hasher.combine(subpath.startPoint[0].bitPattern)
                hasher.combine(subpath.startPoint[1].bitPattern)
                let step = Swift.max(segments.count / 4, 1)
                var index = step - 1
                while index < segments.count {
                    switch segments[index] {
                    case .line(let line):
                        hasher.combine(line.end[0].bitPattern)
                        hasher.combine(line.end[1].bitPattern)

                    case .bezier(let bezier):
                        if let last = bezier.controlPoints.last {
                            hasher.combine(last[0].bitPattern)
                            hasher.combine(last[1].bitPattern)
                        }

                    case .arc, .ellipticalArc:
                        hasher.combine(segments[index])
                    }
                    index += step
                }
                place += stride
            }
            return hasher.finalize()
        }

        /// Keeps outlines made under keys, in order, a key already kept keeping its own.
        mutating func keep(_ made: [(key: Key, outline: Outline)]) {
            for (key, outline) in made where !kept.contains(key) { kept.keep(outline, for: key) }
        }
    }

#endif
