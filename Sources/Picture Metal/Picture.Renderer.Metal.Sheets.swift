#if Metal && canImport(Metal)
    import Cache
    import Hash
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        struct Sheets {
            var kept: __CacheSpans<Key, Kept>

            init(bound: Int = 1 << 30) {
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound / 2, 1))))
            }
        }
    }

    extension Picture.Renderer.Metal.Sheets {
        typealias Key = Hash.Once<Drawn>
    }

    extension Picture.Renderer.Metal.Sheets {
        static let elements = 256

        static func keeps(_ layer: Picture.Layer) -> Bool {
            var budget = elements
            func count(_ picture: Picture) -> Bool {
                for element in picture.elements {
                    budget -= 1
                    guard budget >= 0 else { return false }
                    switch element {
                    case .group(let group): guard count(group.content) else { return false }
                    case .layer(let layer): guard count(layer.content) else { return false }
                    case .shape, .sprites, .scene, .pane: break
                    }
                }
                return true
            }
            return count(layer.content)
        }

        mutating func sheet(_ key: Key) -> Kept? {
            kept.value(for: key)
        }

        mutating func keep(_ sheet: Kept, _ key: Key) {
            kept.keep(sheet, for: key, cost: Cardinal(UInt(sheet.sheet.buffer.length)))
        }
    }
#endif
