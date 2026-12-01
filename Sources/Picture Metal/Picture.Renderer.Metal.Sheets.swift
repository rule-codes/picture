#if Metal && canImport(Metal)
    import Cache
    import Hash_Table_Primitive
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// Layers' finished sheets, kept from one picture to the next so that a layer a film draws again unchanged,
        /// under the same transform, over the same target, is put down from its sheet instead of drawn again: the
        /// same pixels, since what is kept is exactly what drawing it gives. A sheet is kept only once the commands
        /// that drew it have finished, and never one whose drawing read the canvases beneath it. It keeps the
        /// sheets kept or asked for in the last two spans of half of `bound` bytes, in one table that belongs to the
        /// one task that draws through its context.
        struct Sheets {
            var kept: __CacheSpans<Key, Kept>

            init(bound: Int = 1 << 30) {
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound / 2, 1))))
            }
        }
    }

    extension Picture.Renderer.Metal.Sheets {
        /// What decides a layer's sheet, hashed once.
        typealias Key = Hash.Once<Drawn>
    }

    extension Picture.Renderer.Metal.Sheets {
        /// The most elements, nested ones counted, a layer may hold to be kept: a larger one, such as a whole
        /// painting under one grain, costs more to hash every picture than it is likely to save.
        static let elements = 256

        /// Whether a layer is small enough to be kept: at most `elements` elements, counted until there are more.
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

        /// The sheet kept under a key, or nil; one found is thereby asked for in the current span.
        mutating func sheet(_ key: Key) -> Kept? {
            kept.value(for: key)
        }

        /// Keeps a sheet under a key, once the commands that drew it have finished. A sheet let go of is dropped,
        /// never given to the pool: commands still in flight may read it, and hold it until they finish.
        mutating func keep(_ sheet: Kept, _ key: Key) {
            kept.keep(sheet, for: key, cost: Cardinal(UInt(sheet.sheet.buffer.length)))
        }
    }
#endif
