#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        struct Outlines {
            var kept: __CacheSpans<Key, Outline>

            init(bound: Int = 1 << 13) {
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound, 1))))
            }
        }
    }

    extension Picture.Renderer.Metal.Outlines {
        typealias Rings = Picture.Renderer.Edges.Rings

        mutating func found(_ key: Key?) -> Outline? {
            key.flatMap { kept.value(for: $0) }
        }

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
                hasher.combine(subpath.start[0].bitPattern)
                hasher.combine(subpath.start[1].bitPattern)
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

        mutating func keep(_ made: [(key: Key, outline: Outline)]) {
            for (key, outline) in made where !kept.contains(key) { kept.keep(outline, for: key) }
        }
    }

#endif
