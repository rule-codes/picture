#if CPU
    import Bounding
    import Color_Standard
    package import Picture

    extension Picture.Renderer.CPU {
        /// A scene made ready for the GPU: what the glass pass and the pass before it read, as flat rows of single
        /// precision. Places in the raster count from the area's corner, places in eye space from their model's
        /// centre, and depths from the depth at infinity, so that single precision keeps what it can.
        package struct Staged {
            /// The pixels the scene may change.
            package let area: Box

            /// How far a surface may lie, how the haze thickens (its density, then what a depth is taken into a
            /// distance by), and whether depths are those of a perspective lens.
            package let depth: SIMD4<Float>
            package let haze: SIMD4<Float>

            /// Seven rows a triangle: its corners in the raster with their divisors, its corners' normals (the first
            /// with the number of its shade, or -1), and its colour.
            package let opaque: Listed

            /// Two rows a shade: the direction of its light with that direction's length, then its sheen, its power,
            /// and where its ramp begins and how many stops it has.
            package let shades: [SIMD4<Float>]
            package let ramps: [Picture.Gradient.Ramp]

            /// Six rows a triangle: its corners in the raster with their divisors, then its corners' normals, the
            /// first with its model and the second with its place among the solids.
            package let glass: Listed

            /// Ten rows a model, as the glass kernel's `Model` reads them.
            package let models: [SIMD4<Float>]

            /// The trees of the bodies' triangles, two rows a node, and the triangles they hold, six rows each.
            package let nodes: [SIMD4<Float>]
            package let solids: [SIMD4<Float>]

            /// The indices of the bodies that part colours, at every wavelength of every spectrum.
            package let indices: [Float]

            /// The deviations of the frosts, in pixels.
            package let frosts: [Double]

            /// How far aside the glass reads.
            package let aside: Int

            /// The box the shadows fall in and how far from the outline they reach, in pixels.
            package let outlined: Box
            package let reach: Int
        }
    }

    extension Picture.Renderer.CPU.Staged {
        /// The sample points along each side of a pixel, and the side of a tile.
        package static var samples: Int { Picture.Renderer.CPU.samples }
        package static var side: Int { Picture.Renderer.CPU.tile }

        /// How many points a silhouette has along each side of a pixel.
        package static var fine: Int { Picture.Renderer.CPU.Silhouette.fine }

        /// How far the weights of every spectrum go: for each count where its own begin and how many there are, and
        /// the weights of red, green and blue one after another.
        package static let spectra: (places: [SIMD2<Int32>], weights: [SIMD4<Float>]) = {
            var places: [SIMD2<Int32>] = []
            var weights: [SIMD4<Float>] = []
            for spectrum in Picture.Renderer.CPU.Spectra.table {
                places.append(SIMD2(Int32(clamping: weights.count), Int32(clamping: spectrum.wavelengths.count)))
                for weight in spectrum.weights { weights.append(SIMD4(Float(weight.red), Float(weight.green), Float(weight.blue), 0)) }
            }
            return (places, weights)
        }()

        /// The distinct frosts of a scene's glasses.
        package static func levels(_ scene: Picture.Scene) -> [Double] {
            var levels: [Double] = []
            for model in scene.models {
                guard case .glass(let glass, _) = model.material, !glass.frost.isNaN, !levels.contains(glass.frost) else { continue }
                levels.append(glass.frost)
            }
            return levels
        }
    }

    extension Picture.Renderer.CPU.Staged {
        /// A scene under a state on a canvas of a box, or nil where it draws nothing there.
        package init?(_ scene: Picture.Scene, _ state: Picture.Renderer.CPU.State, in box: Picture.Renderer.CPU.Box) {
            let stage = Picture.Renderer.CPU.Stage(scene, state.transform, samples: Self.samples)
            let area = stage.bounds.intersection(state.reach(in: box))
            guard area.area > 0 else { return nil }
            let projection = scene.camera.projection
            let clip = projection.coefficients
            let perspective = projection.kind == .perspective
            let infinity = perspective ? -clip[2][2] : clip[2][3]
            let scale = abs(state.transform.linear.determinant).squareRoot()
            func corner(_ point: Point<3, Double>, _ divisor: Double) -> SIMD4<Float> {
                SIMD4(Float(point[0] - Double(area.left)), Float(point[1] - Double(area.top)), Float(point[2] - infinity), Float(divisor))
            }
            func row(_ vector: Vector<3, Double>, _ last: Float = 0) -> SIMD4<Float> {
                SIMD4(Float(vector[0]), Float(vector[1]), Float(vector[2]), last)
            }
            func turned(_ vector: Vector<3, Double>, _ eye: Matrix<4, 4, Double>) -> Vector<3, Double> {
                Vector([
                    eye[0, 0] * vector[0] + eye[0, 1] * vector[1] + eye[0, 2] * vector[2],
                    eye[1, 0] * vector[0] + eye[1, 1] * vector[1] + eye[1, 2] * vector[2],
                    eye[2, 0] * vector[0] + eye[2, 1] * vector[1] + eye[2, 2] * vector[2],
                ])
            }

            var opaque = Listed()
            var shades: [SIMD4<Float>] = []
            var shadeOf = [Int](repeating: -1, count: stage.ramps.count)
            var starts: [Int] = [0]
            var total = 0
            for ramp in stage.ramps {
                total += ramp.pixels.count
                starts.append(total)
            }
            for (number, triangle) in stage.opaque.enumerated() {
                let facet = stage.lights[number]
                var shade: Float = -1
                if let facet {
                    if shadeOf[facet.ramp] < 0 {
                        shadeOf[facet.ramp] = shades.count / 2
                        let reach = facet.shade.reach.isFinite ? facet.shade.reach : 0
                        shades.append(row(facet.shade.toward, Float(reach)))
                        shades.append(SIMD4(Float(facet.shade.sheen), Float(facet.shade.power), Float(starts[facet.ramp]), Float(stage.ramps[facet.ramp].pixels.count)))
                    }
                    shade = Float(shadeOf[facet.ramp])
                }
                (0..<3).forEach { side in opaque.rows.append(corner(triangle[side], facet?.divisors[side] ?? 1)) }
                (0..<3).forEach { side in
                    opaque.rows.append(facet.map { row(turned($0.normals[side], $0.eye), side == 0 ? shade : 0) } ?? SIMD4(0, 0, 0, side == 0 ? -1 : 0))
                }
                opaque.rows.append(Picture.Renderer.CPU.components(stage.colors[number]))
            }
            opaque.list(Picture.Renderer.CPU.Stage.tiles(stage.opaque, over: area))

            let levels = Self.levels(scene)
            let lens = Picture.Renderer.CPU.Lens(scene, state.transform)
            let eyes = scene.models.map { scene.camera.eye(of: $0.transform) }
            var models: [SIMD4<Float>] = []
            var nodes: [SIMD4<Float>] = []
            var solids: [SIMD4<Float>] = []
            var indices: [Float] = []
            var placed = [Int](repeating: -1, count: stage.surfaces.count)
            var numbers = [[Int]](repeating: [], count: scene.models.count)
            for (number, surface) in stage.surfaces.enumerated() { numbers[surface.model].append(number) }
            for (number, model) in scene.models.enumerated() {
                guard case .glass(let glass, _) = model.material else {
                    models += [SIMD4<Float>](repeating: .zero, count: 10)
                    continue
                }
                let shading = Picture.Glass.Shading(glass, studio: state.studio)
                let level = levels.firstIndex(of: glass.frost) ?? -1
                var bend: Float = 0
                if case .skin(let amount) = glass.surface { bend = Float(amount) }
                let strength = shading.adaptation.map { Float(Swift.min(Swift.max($0.strength, 0), 1)) } ?? 0
                models.append(Picture.Renderer.CPU.components(shading.tint))
                models.append(SIMD4(shading.gain, shading.saturation, strength, shading.target))
                guard let body = glass.body, let measure = Picture.Renderer.CPU.Body(model, eye: eyes[number], lens: lens, scale: scale), !numbers[number].isEmpty else {
                    models.append(SIMD4(Float(shading.through), 0, bend, 0))
                    models += [SIMD4<Float>](repeating: .zero, count: 4)
                    models.append(SIMD4(0, 0, 0, Float(level)))
                    models += [SIMD4<Float>](repeating: .zero, count: 2)
                    continue
                }
                let own = numbers[number].map { stage.surfaces[$0] }
                let solid = Picture.Renderer.CPU.Solid(own, eye: eyes[number])
                let root = solid.hierarchy.nodes[0].box
                let centre = Vector<3, Double>([(root.lower[0] + root.upper[0]) / 2, (root.lower[1] + root.upper[1]) / 2, (root.lower[2] + root.upper[2]) / 2])
                let size = (root.upper - root.lower).length
                let base = nodes.count / 2
                let first = solids.count / 6
                for node in solid.hierarchy.nodes {
                    let link = node.count > 0 ? first + node.first : base + node.second
                    let slack = Float(size) * 1e-6
                    let lower = row(node.box.lower - centre, Float(link)) - SIMD4(slack, slack, slack, 0)
                    let upper = row(node.box.upper - centre, Float(node.count)) + SIMD4(slack, slack, slack, 0)
                    nodes.append(lower)
                    nodes.append(upper)
                }
                for (position, primitive) in solid.hierarchy.order.enumerated() {
                    placed[numbers[number][primitive]] = first + position
                    (0..<3).forEach { side in solids.append(row(own[primitive].corners.places[side] - centre)) }
                    (0..<3).forEach { side in solids.append(row(solid.normals[primitive][side])) }
                }
                models.append(SIMD4(Float(shading.through), 1, 0, Float(measure.thickness)))
                models.append(row(centre, Float(measure.plane - centre[2])))
                for row in lens.rows(around: centre, from: area) { models.append(row) }
                models.append(SIMD4(Float(base), lens.converging ? 1 : 0, Float(Swift.max(size * 1e-5, 1e-12)), Float(level)))
                let spectra = Picture.Renderer.CPU.Spectra.Indices(body)
                models.append(SIMD4(Float(spectra.own.value), Float(spectra.short.value), Float(spectra.long.value), spectra.dispersive ? 1 : 0))
                models.append(SIMD4(Float(indices.count), 0, 0, 0))
                indices += spectra.indices.map { Float($0.value) }
            }

            var glass = Listed()
            for (number, triangle) in stage.glass.enumerated() {
                let surface = stage.surfaces[number]
                (0..<3).forEach { side in glass.rows.append(corner(triangle[side], surface.corners.divisors[side])) }
                (0..<3).forEach { side in
                    let last = side == 0 ? Float(surface.model) : (side == 1 ? Float(placed[number]) : 0)
                    glass.rows.append(row(turned(surface.corners.normals[side], eyes[surface.model]), last))
                }
            }
            if !stage.glass.isEmpty { glass.list(Picture.Renderer.CPU.Stage.tiles(stage.glass, over: area)) }

            let haze = scene.haze
            let measured = perspective ? clip[2][3] : -1 / clip[2][2]
            var shadowed = 0.0
            var soft = 0.0
            if !stage.glass.isEmpty {
                for shadow in scene.shadows where shadow.color.alpha > 0 {
                    let fading = 4 * Swift.max(shadow.softness, 0) * scale
                    soft = Swift.max(soft, fading)
                    shadowed = Swift.max(shadowed, (abs(shadow.offset[0]) + abs(shadow.offset[1])) * scale + fading)
                }
            }
            let grown = Int(Swift.min(shadowed, 4096)) + 2
            self.init(
                area: area,
                depth: SIMD4(Float(projection.depth.range.upperBound - infinity), Float(haze?.density ?? 0), Float(measured), perspective ? 1 : 0),
                haze: haze.map { Picture.Renderer.CPU.components($0.color.pixel) } ?? .zero,
                opaque: opaque,
                shades: shades,
                ramps: stage.ramps,
                glass: glass,
                models: models,
                nodes: nodes,
                solids: solids,
                indices: indices,
                frosts: levels.map { $0 * scale },
                aside: Swift.max(area.width, area.height) / 2,
                outlined: area.expanded(grown, grown).intersection(state.reach(in: box)),
                reach: Int(Swift.min(soft, 4096).rounded(.up)) + 2
            )
        }
    }

    extension Picture.Renderer.CPU.Lens {
        /// The map from a place in eye space, counted from a centre, to the raster, counted from a box's corner, as
        /// rows of x, of y and of what both are divided by; all zero where there is no viewport.
        func rows(around centre: Vector<3, Double>, from box: Picture.Renderer.CPU.Box) -> [SIMD4<Float>] {
            guard let viewport else { return [.zero, .zero, .zero] }
            let clip = projection.coefficients
            func moved(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
                let point = viewport.point(Point(x: x, y: y))
                return (map.applied(to: Vector([point.x, point.y]))[0] - Double(box.left), map.applied(to: Vector([point.x, point.y]))[1] - Double(box.top))
            }
            let (origin, right, up) = (moved(0, 0), moved(1, 0), moved(0, 1))
            func row(_ across: Double, _ along: Double, _ still: Double) -> SIMD4<Float> {
                func entry(_ column: Int) -> Double { across * clip[0][column] + along * clip[1][column] + still * clip[3][column] }
                let last = entry(0) * centre[0] + entry(1) * centre[1] + entry(2) * centre[2] + entry(3)
                return SIMD4(Float(entry(0)), Float(entry(1)), Float(entry(2)), Float(last))
            }
            return [
                row(right.x - origin.x, up.x - origin.x, origin.x),
                row(right.y - origin.y, up.y - origin.y, origin.y),
                row(0, 0, 1),
            ]
        }
    }
#endif
