#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        /// The outlines a picture's shapes will ask for that depend on no canvas: a fill's flattened rings under
        /// its transform, and a stroke's pieces. They are a pure function of the picture, so they are listed and
        /// worked out away from the context, by whoever is about to draw the picture, and handed to it before it
        /// draws; the context then finds them where it would have made them.
        struct Wanted: Sendable {
            var items: [Item] = []
            /// The parts the picture paints with, each once, and for each the part it stands in.
            var parts: [(key: Picture.Renderer.Metal.Images.Key, within: Int?)] = []
        }
    }

    extension Picture.Renderer.Metal.Outlines.Wanted {
        /// The parts a picture drawn under the dark studio over a box paints with, as deep as they go, and no
        /// outlines: what a context is asked about first, to say which it keeps.
        init(parts picture: Picture, in box: Picture.Renderer.CPU.Box) {
            var seen: [Picture.Renderer.Metal.Images.Key: Int] = [:]
            gather(picture, .identity, .dark, in: box, within: nil, &seen, kept: nil)
        }

        /// The outlines a picture drawn under the dark studio over a box will ask for, as deep as its parts go,
        /// but for the parts `kept` says a context keeps, by their place among `parts`: their sheets are read
        /// and their pictures not drawn.
        init(_ picture: Picture, in box: Picture.Renderer.CPU.Box, kept: [Bool]) {
            var seen: [Picture.Renderer.Metal.Images.Key: Int] = [:]
            gather(picture, .identity, .dark, in: box, within: nil, &seen, kept: kept)
        }

        /// Walks a picture as the context's drawing does. Without `kept` it lists parts alone; with it, it lists
        /// the outlines too and stays out of the parts kept.
        mutating func gather(
            _ picture: Picture,
            _ transform: Picture.Transform,
            _ studio: Picture.Studio,
            in box: Picture.Renderer.CPU.Box,
            within part: Int?,
            _ seen: inout [Picture.Renderer.Metal.Images.Key: Int],
            kept: [Bool]?
        ) {
            let listing = kept != nil && Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse != nil
            for element in picture.elements {
                switch element {
                case .shape(let shape):
                    guard Picture.Renderer.Metal.Fallback(element) == nil else { continue }
                    if listing {
                        let hashed = Picture.Renderer.Metal.Outlines.fingerprint(shape.path)
                        if let fill = shape.fill, Self.reaches(shape.path, transform, box) {
                            let key = Picture.Renderer.Metal.Outlines.Key(
                                path: shape.path,
                                hashed: hashed,
                                transform: transform,
                                evenOdd: fill.rule == .evenodd,
                                pen: nil,
                                tolerance: 0
                            )
                            items.append(Item(key: key, transform: transform, part: part))
                        }
                        if let stroke = shape.stroke {
                            let key = Picture.Renderer.Metal.Outlines.Key(
                                path: shape.path,
                                hashed: hashed,
                                transform: nil,
                                evenOdd: false,
                                pen: stroke.pen,
                                tolerance: Picture.Renderer.Edges.tolerance(transform)
                            )
                            items.append(Item(key: key, transform: transform, part: part))
                        }
                    }
                    for paint in [shape.fill?.paint, shape.stroke?.paint] {
                        guard case .image(let image) = paint, let (inner, source) = Picture.Renderer.Metal.Images.part(image) else { continue }
                        let key = Picture.Renderer.Metal.Images.Key(source, under: studio)
                        guard seen[key] == nil else { continue }
                        let place = parts.count
                        seen[key] = place
                        parts.append((key, part))
                        if let kept, place < kept.count, kept[place] { continue }
                        guard let size = Picture.Renderer.Metal.Images.size(inner) else { continue }
                        let left = inner.rectangle.llx.underlying
                        let top = inner.rectangle.lly.underlying
                        let moved = Picture.Transform(rows: [[inner.scale, 0, -left * inner.scale], [0, inner.scale, -top * inner.scale]])
                        let sheet = Picture.Renderer.CPU.Box(left: 0, top: 0, right: size.width, bottom: size.height)
                        gather(inner.picture, moved, studio, in: sheet, within: place, &seen, kept: kept)
                    }

                case .group(let group):
                    gather(group.content, transform.multiplied(by: group.transform), group.studio ?? studio, in: box, within: part, &seen, kept: kept)

                case .layer(let layer):
                    gather(layer.content, transform, studio, in: box, within: part, &seen, kept: kept)

                case .sprites, .scene, .pane:
                    break
                }
            }
        }

        /// Whether a path under a transform may reach into a box: whether the box of its own bounds does, taken
        /// through the transform, which never says no for a path that reaches in.
        static func reaches(_ path: Picture.Plane.Path, _ transform: Picture.Transform, _ box: Picture.Renderer.CPU.Box) -> Bool {
            guard let bounds = path.boundingBox else { return false }
            var left = Double.infinity
            var top = Double.infinity
            var right = -Double.infinity
            var bottom = -Double.infinity
            for (x, y) in [
                (bounds.llx.underlying, bounds.lly.underlying), (bounds.urx.underlying, bounds.lly.underlying),
                (bounds.llx.underlying, bounds.ury.underlying), (bounds.urx.underlying, bounds.ury.underlying),
            ] {
                let across = transform[0, 0] * x + transform[0, 1] * y + transform[0, 2]
                let down = transform[1, 0] * x + transform[1, 1] * y + transform[1, 2]
                left = Swift.min(left, across)
                right = Swift.max(right, across)
                top = Swift.min(top, down)
                bottom = Swift.max(bottom, down)
            }
            guard left.isFinite, top.isFinite, right.isFinite, bottom.isFinite else { return true }
            return right >= Double(box.left) - 1 && left <= Double(box.right) + 1 && bottom >= Double(box.top) - 1 && top <= Double(box.bottom) + 1
        }

        /// The outlines worked out, by their keys; one that cannot be made is left out, for the context to meet
        /// the failure where it draws the shape.
        func made() -> [Picture.Renderer.Metal.Outlines.Key: Picture.Renderer.Metal.Outlines.Outline] {
            var made: [Picture.Renderer.Metal.Outlines.Key: Picture.Renderer.Metal.Outlines.Outline] = [:]
            made.reserveCapacity(items.count)
            for item in items where made[item.key] == nil {
                do throws(Picture.Renderer.Error) {
                    if let pen = item.key.pen {
                        made[item.key] = try Picture.Renderer.Edges.stroking(item.key.path, with: pen, tolerance: item.key.tolerance).map { .rings($0) } ?? .left
                    } else {
                        made[item.key] = .rings(try Picture.Renderer.Edges.filling(item.key.path.transformed(by: item.transform)))
                    }
                } catch {
                    continue
                }
            }
            return made
        }
    }

    extension Picture.Renderer.Metal.Stores {
        /// For each part a picture paints with, whether this context will read its sheet without drawing its
        /// picture: it keeps the part, or a picture drawn before this one `claimed` it, or it stands in such a
        /// part. The parts neither kept nor claimed are given too, for their picture to claim.
        func kept(
            _ wanted: Picture.Renderer.Metal.Outlines.Wanted,
            claimed: (Picture.Renderer.Metal.Images.Key) -> Bool
        ) -> (kept: [Bool], parts: [Picture.Renderer.Metal.Images.Key]) {
            var kept = [Bool](repeating: false, count: wanted.parts.count)
            var parts: [Picture.Renderer.Metal.Images.Key] = []
            for (place, part) in wanted.parts.enumerated() {
                if part.within.map({ kept[$0] }) ?? false {
                    kept[place] = true
                } else if images.kept.contains(part.key) || claimed(part.key) {
                    kept[place] = true
                } else {
                    parts.append(part.key)
                }
            }
            return (kept, parts)
        }
    }
#endif
