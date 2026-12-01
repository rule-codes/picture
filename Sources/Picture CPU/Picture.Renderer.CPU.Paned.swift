#if CPU
    import Numeric
    package import Picture

    extension Picture.Renderer.CPU {
        /// A pane made ready for the GPU, as flat rows of single precision, its places counted from the middle of its
        /// region's box.
        package struct Paned {
            /// The pixels its glass may change, and those its shadows may.
            package let inside: Box
            package let outer: Box

            /// How far from a pixel its glass reads, and the deviation of its frost, in pixels.
            package let margin: Int
            package let deviation: Double

            /// How far beyond its glass the picture before it is wanted, in pixels.
            package let spread: Int

            /// Two rows a step of its region, then the edges of the region's paths; and how many steps.
            package let region: [SIMD4<Float>]
            package let steps: Int

            /// Ten rows, as the glass kernel's `Model` reads them, and the indices of a body that parts colours.
            package let model: [SIMD4<Float>]
            package let indices: [Float]

            /// The rows from the raster, counted from `outer`'s corner, into the pane's own places.
            package let across: SIMD4<Float>
            package let down: SIMD4<Float>

            /// Its thickness, its rim, its profile, and how many pixels a unit of it is.
            package let shape: SIMD4<Float>
        }
    }

    extension Picture.Renderer.CPU.Paned {
        package init?(_ pane: Picture.Glass.Pane, _ state: Picture.Renderer.CPU.State, in box: Picture.Renderer.CPU.Box) {
            let transform = state.transform
            let scale = abs(transform.linear.determinant).squareRoot()
            guard let inverse = state.inverse, scale > 0, scale.isFinite, let rectangle = pane.region.boundingBox else { return nil }
            let reach = state.reach(in: box)
            let outer = Picture.Renderer.CPU.Slab.bounds(of: pane, transform).intersection(reach)
            guard outer.area > 0 else { return nil }
            let inside = Picture.Renderer.CPU.Box(rectangle, transform).expanded(1, 1).intersection(reach)
            let margin = Int((Picture.Renderer.CPU.Slab.reach(of: pane, scale: scale) * scale).rounded(.up)) + 2
            let centre = (
                x: (rectangle.llx.underlying + rectangle.urx.underlying) / 2,
                y: (rectangle.lly.underlying + rectangle.ury.underlying) / 2
            )
            var steps: [SIMD4<Float>] = []
            var edges: [SIMD4<Float>] = []
            func place(_ point: Picture.Plane.Point<2>) -> SIMD2<Float> { SIMD2(Float(point[0] - centre.x), Float(point[1] - centre.y)) }
            func boxed(_ rectangle: Picture.Plane.Rectangle, _ radius: Double, _ exponent: Double?) {
                let low = (Swift.min(rectangle.llx.underlying, rectangle.urx.underlying), Swift.min(rectangle.lly.underlying, rectangle.ury.underlying))
                let high = (Swift.max(rectangle.llx.underlying, rectangle.urx.underlying), Swift.max(rectangle.lly.underlying, rectangle.ury.underlying))
                let half = ((high.0 - low.0) / 2, (high.1 - low.1) / 2)
                let round = Swift.min(Swift.max(radius.isNaN ? 0 : radius, 0), Swift.min(half.0, half.1))
                let power = exponent.map { Swift.max($0.isNaN ? 2 : $0, 1) } ?? 0
                steps.append(SIMD4(exponent == nil ? 1 : 2, Float(round), Float(power), 0))
                steps.append(SIMD4(Float((low.0 + high.0) / 2 - centre.x), Float((low.1 + high.1) / 2 - centre.y), Float(half.0), Float(half.1)))
            }
            func write(_ region: Picture.Plane.Region) -> Bool {
                switch region {
                case .ball(let circle):
                    let middle = place(circle.center)
                    steps.append(SIMD4(0, 0, 0, 0))
                    steps.append(SIMD4(middle.x, middle.y, Float(circle.radius.underlying), 0))

                case .rectangle(let rectangle, let radius):
                    boxed(rectangle, radius, nil)

                case .superellipse(let shape):
                    boxed(shape.rectangle, shape.radius, shape.exponent)

                case .path(let path):
                    let start = edges.count
                    for subpath in path.subpaths {
                        let first = place(subpath.startPoint)
                        var previous = first
                        for segment in subpath.segments {
                            guard let end = segment.endPoint else { continue }
                            edges.append(SIMD4(lowHalf: previous, highHalf: place(end)))
                            previous = place(end)
                        }
                        edges.append(SIMD4(lowHalf: previous, highHalf: first))
                    }
                    steps.append(SIMD4(3, Float(start), Float(edges.count - start), 0))
                    steps.append(.zero)

                case .union(let regions, let radius):
                    guard let first = regions.first, write(first) else { return false }
                    for region in regions.dropFirst() {
                        guard write(region) else { return false }
                        steps.append(SIMD4(4, radius.isFinite ? Float(radius) : 0, 0, 0))
                        steps.append(.zero)
                    }
                }
                return true
            }
            guard write(pane.region) else { return nil }

            let shading = Picture.Glass.Shading(pane.glass, studio: state.studio)
            var bend: Float = 0
            if case .skin(let amount) = pane.glass.surface { bend = Float(amount) }
            let strength = shading.adaptation.map { Float(Swift.min(Swift.max($0.strength, 0), 1)) } ?? 0
            let spectra = pane.glass.body.map(Picture.Renderer.CPU.Spectra.Indices.init)
            self.init(
                inside: inside,
                outer: outer,
                margin: margin,
                deviation: pane.glass.frost * scale,
                spread: margin + Int(Swift.min(4 * Swift.max(pane.glass.frost, 0) * scale, 4096).rounded(.up)),
                region: steps + edges,
                steps: steps.count / 2,
                model: [
                    Picture.Renderer.CPU.components(shading.tint),
                    SIMD4(shading.gain, shading.saturation, strength, shading.target),
                    SIMD4(Float(shading.through), spectra == nil ? 0 : 1, bend, Float(pane.thickness)),
                    SIMD4(0, 0, 0, Float(-Swift.max(pane.distance, 0))),
                    SIMD4(Float(transform[0, 0]), Float(-transform[0, 1]), 0, 0),
                    SIMD4(Float(transform[1, 0]), Float(-transform[1, 1]), 0, 0),
                    SIMD4(0, 0, 0, 1),
                    SIMD4(0, 0, Float(1e-5 * Swift.max(pane.thickness, 1)), 0),
                    spectra.map { SIMD4(Float($0.own.value), Float($0.short.value), Float($0.long.value), $0.dispersive ? 1 : 0) } ?? .zero,
                    .zero,
                ],
                indices: spectra?.indices.map { Float($0.value) } ?? [],
                across: SIMD4(
                    Float(inverse[0, 0]),
                    Float(inverse[0, 1]),
                    Float(inverse[0, 0] * Double(outer.left) + inverse[0, 1] * Double(outer.top) + inverse[0, 2] - centre.x),
                    0
                ),
                down: SIMD4(
                    Float(inverse[1, 0]),
                    Float(inverse[1, 1]),
                    Float(inverse[1, 0] * Double(outer.left) + inverse[1, 1] * Double(outer.top) + inverse[1, 2] - centre.y),
                    0
                ),
                shape: SIMD4(Float(pane.thickness), Float(pane.rim), Float(Swift.max(pane.profile, 1)), Float(scale))
            )
        }
    }
#endif
