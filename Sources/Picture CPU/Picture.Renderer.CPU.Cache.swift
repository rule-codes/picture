#if CPU
    import Cache
    package import Picture

    extension Picture.Renderer.CPU {
        package struct Cache: Sendable {
            let bound: Int
            var kept: __CacheSpans<Key, Kept>

            package init(bound: Int) {
                self.bound = bound
                self.kept = __CacheSpans(capacity: Cardinal(UInt(Swift.max(bound / 2, 1))))
            }
        }
    }

    extension Picture.Renderer.CPU.Cache {
        package mutating func raster(for key: Key) -> (raster: Raster<Picture.Pixel>, hash: Int)? {
            kept.value(for: key).map { ($0.raster, $0.hash) }
        }

        package func holds(_ key: Key) -> Bool {
            kept.contains(key)
        }

        package func ready(among keys: Set<Key>) -> Set<Key> {
            keys.filter { key in
                key.source.pictures.allSatisfy { missing($0, under: key.studio).isEmpty }
            }
        }

        package mutating func keep(_ raster: Raster<Picture.Pixel>, hash: Int, for key: Key) {
            let size = raster.pixels.count
            guard size <= bound, !holds(key) else { return }
            kept.keep(Kept(raster: raster, hash: hash), for: key, cost: Cardinal(UInt(size)))
        }

        @discardableResult
        package mutating func keep(_ raster: Raster<Picture.Pixel>, for key: Key) -> (raster: Raster<Picture.Pixel>, hash: Int) {
            var hasher = Hasher()
            hasher.combine(raster)
            let hash = hasher.finalize()
            keep(raster, hash: hash, for: key)
            return (raster, hash)
        }

        package static func keys(
            of picture: Picture,
            under studio: Picture.Studio,
            leaving: (Picture.Image) -> Bool = { _ in false }
        ) -> (keys: [Key], order: [Int]) {
            var places: [Key: Int] = [:]
            var keys: [Key] = []
            var order: [Int] = []
            Picture.Renderer.CPU.images(of: picture, under: studio) { image, studio in
                guard case .drawing(let source) = image.content, !leaving(image) else { return }
                let key = Key(source, under: studio)
                if let place = places[key] {
                    order.append(place)
                } else {
                    places[key] = keys.count
                    order.append(keys.count)
                    keys.append(key)
                }
            }
            return (keys, order)
        }

        package func missing(
            _ picture: Picture,
            under studio: Picture.Studio = .dark,
            leaving: (Picture.Image) -> Bool = { _ in false }
        ) -> [Key] {
            Self.keys(of: picture, under: studio, leaving: leaving).keys.filter { !holds($0) }
        }

        package mutating func resolved<E: Swift.Error>(
            _ picture: Picture,
            under studio: Picture.Studio = .dark,
            leaving: (Picture.Image) -> Bool = { _ in false },
            draw: (Key) throws(E) -> Raster<Picture.Pixel>
        ) throws(E) -> Picture {
            let (keys, order) = Self.keys(of: picture, under: studio, leaving: leaving)
            guard !keys.isEmpty else { return picture }
            var found: [(raster: Raster<Picture.Pixel>, hash: Int)] = []
            found.reserveCapacity(keys.count)
            for key in keys {
                if let kept = raster(for: key) {
                    found.append(kept)
                } else {
                    found.append(keep(try draw(key), for: key))
                }
            }
            var places = order.makeIterator()
            return Picture.Renderer.CPU.mapped(picture) { image in
                guard case .drawing = image.content, !leaving(image), let place = places.next(), place >= 0, place < found.count else { return image }
                let made = found[place]
                return image.holding(made.raster, hash: made.hash)
            }
        }
    }

    extension Picture.Renderer.CPU.Cache {
        package static func sources(of picture: Picture, under studio: Picture.Studio, into named: inout Set<Key>) {
            var found: [Key] = []
            Picture.Renderer.CPU.images(of: picture, under: studio) { image, studio in
                if case .drawing(let source) = image.content { found.append(Key(source, under: studio)) }
            }
            for key in found where named.insert(key).inserted {
                for inner in key.source.pictures {
                    sources(of: inner, under: key.studio, into: &named)
                }
            }
        }
    }

    extension Picture.Renderer.CPU {
        static func images(of picture: Picture, under studio: Picture.Studio, _ body: (Picture.Image, Picture.Studio) -> Void) {
            for element in picture.elements {
                switch element {
                case .shape(let shape):
                    if case .image(let image) = shape.fill?.paint { body(image, studio) }
                    if case .image(let image) = shape.stroke?.paint { body(image, studio) }

                case .group(let group): images(of: group.content, under: group.studio ?? studio, body)

                case .layer(let layer): images(of: layer.content, under: studio, body)

                case .sprites, .scene, .pane: break
                }
            }
        }

        static func mapped(_ picture: Picture, _ change: (Picture.Image) -> Picture.Image) -> Picture {
            Picture(
                picture.elements.map { element in
                    switch element {
                    case .shape(var shape):
                        if case .image(let image) = shape.fill?.paint { shape.fill?.paint = .image(change(image)) }
                        if case .image(let image) = shape.stroke?.paint { shape.stroke?.paint = .image(change(image)) }
                        return .shape(shape)

                    case .group(var group):
                        group.content = mapped(group.content, change)
                        return .group(group)

                    case .layer(var layer):
                        layer.content = mapped(layer.content, change)
                        return .layer(layer)

                    case .sprites, .scene, .pane:
                        return element
                    }
                }
            )
        }
    }
#endif
