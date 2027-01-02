#if CPU
    import Bounding
    import Color
    package import Picture
    import Standard_Library_Extensions

    extension Picture.Renderer.CPU {
        package struct Staged {
            package let area: Box

            package let depth: SIMD4<Float>
            package let haze: SIMD4<Float>

            package let opaque: Listed

            package let shades: [SIMD4<Float>]
            package let ramps: [Picture.Gradient.Ramp]

            package let glass: Listed

            package let models: [SIMD4<Float>]

            package let nodes: [SIMD4<Float>]
            package let solids: [SIMD4<Float>]

            package let indices: [Float]

            package let frosts: [Double]

            package let aside: Int

            package let outlined: Box
            package let reach: Int
        }
    }

    extension Picture.Renderer.CPU.Staged {
        package static var samples: Int { Picture.Renderer.CPU.samples }
        package static var side: Int { Picture.Renderer.CPU.tile }

        package static var fine: Int { Picture.Renderer.CPU.Silhouette.fine }

        package static let spectra: (places: [SIMD2<Int32>], weights: [SIMD4<Float>]) = {
            var places: [SIMD2<Int32>] = []
            var weights: [SIMD4<Float>] = []
            places.reserveCapacity(Picture.Renderer.CPU.Spectra.table.count)
            weights.reserveCapacity(Picture.Renderer.CPU.Spectra.table.reduce(0) { $0 &+ $1.weights.count })
            for spectrum in Picture.Renderer.CPU.Spectra.table {
                places.append(SIMD2(Int32(clamping: weights.count), Int32(clamping: spectrum.wavelengths.count)))
                for weight in spectrum.weights { weights.append(SIMD4(Float(weight.red), Float(weight.green), Float(weight.blue), 0)) }
            }
            return (places, weights)
        }()

        package static func levels(_ scene: Picture.Scene) -> [Double] {
            var levels: [Double] = []
            levels.reserveCapacity(scene.models.count)
            for model in scene.models {
                guard case .glass(let glass, _) = model.material, !glass.frost.isNaN, !levels.contains(glass.frost) else { continue }
                levels.append(glass.frost)
            }
            return levels
        }
    }

    extension Picture.Renderer.CPU.Staged {
        package init?(_ scene: Picture.Scene, _ state: Picture.Renderer.CPU.State, in box: Picture.Renderer.CPU.Box) {
            let stage = Picture.Renderer.CPU.Stage(scene, state.transform, samples: Self.samples)
            let area = stage.bounds.intersection(state.reach(in: box))
            guard area.area > 0 else { return nil }
            let projection = scene.camera.projection
            let clip = projection.coefficients
            let perspective = projection.kind == .perspective
            let infinity = perspective ? -clip[2][2] : clip[2][3]
            let scale = state.transform.linear.determinant.magnitude.squareRoot()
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
            var places: [SIMD2<Float>] = []
            places.reserveCapacity(stage.ramps.count)
            var total = 0
            for ramp in stage.ramps {
                places.append(SIMD2(Float(total), Float(ramp.pixels.count)))
                total &+= ramp.pixels.count
            }
            var written = -1
            for ((triangle, facet), color) in zip(zip(stage.opaque, stage.lights), stage.colors) {
                var shade: Float = -1
                if let facet {
                    if facet.ramp != written, let place = places.element(at: facet.ramp) {
                        written = facet.ramp
                        let reach = facet.shade.reach.isFinite ? facet.shade.reach : 0
                        shades.append(row(facet.shade.toward, Float(reach)))
                        shades.append(SIMD4(Float(facet.shade.sheen), Float(facet.shade.power), place.x, place.y))
                    }
                    shade = Float(shades.count / 2 - 1)
                }
                for side in (0..<3) { opaque.rows.append(corner(triangle[side], facet?.divisors[side] ?? 1)) }
                for side in (0..<3) {
                    opaque.rows.append(facet.map { row(turned($0.normals[side], $0.eye), side == 0 ? shade : 0) } ?? SIMD4(0, 0, 0, side == 0 ? -1 : 0))
                }
                opaque.rows.append(Picture.Renderer.CPU.components(color))
            }
            opaque.list(Picture.Renderer.CPU.Stage.tiles(stage.opaque, over: area))

            let levels = Self.levels(scene)
            let lens = Picture.Renderer.CPU.Lens(scene, state.transform)
            let eyes = scene.models.map { scene.camera.eye(of: $0.transform) }
            var models: [SIMD4<Float>] = []
            var nodes: [SIMD4<Float>] = []
            var solids: [SIMD4<Float>] = []
            var indices: [Float] = []
            var placed: [Int] = []
            placed.reserveCapacity(stage.surfaces.count)
            var rest = stage.surfaces[...]
            for ((number, model), eye) in zip(scene.models.enumerated(), eyes) {
                let own = Array(rest.prefix { $0.model == number })
                rest = rest.dropFirst(own.count)
                guard case .glass(let glass, _) = model.material else {
                    for _ in 0..<10 { models.append(.zero) }
                    continue
                }
                let shading = Picture.Glass.Shading(glass, studio: state.studio)
                let level = levels.firstIndex(of: glass.frost) ?? -1
                var bend: Float = 0
                if case .skin(let amount) = glass.surface { bend = Float(amount) }
                let strength = shading.adaptation.map { Float(Swift.min(Swift.max($0.strength, 0), 1)) } ?? 0
                models.append(Picture.Renderer.CPU.components(shading.tint))
                models.append(SIMD4(shading.gain, shading.saturation, strength, shading.target))
                guard let body = glass.body, let measure = Picture.Renderer.CPU.Body(model, eye: eye, lens: lens, scale: scale),
                    case let solid = Picture.Renderer.CPU.Solid(own, eye: eye), let root = solid.hierarchy.nodes.first?.box
                else {
                    models.append(SIMD4(Float(shading.through), 0, bend, 0))
                    for _ in 0..<4 { models.append(.zero) }
                    models.append(SIMD4(0, 0, 0, Float(level)))
                    for _ in 0..<2 { models.append(.zero) }
                    for _ in own { placed.append(-1) }
                    continue
                }
                let centre = Vector<3, Double>([(root.lower[0] + root.upper[0]) / 2, (root.lower[1] + root.upper[1]) / 2, (root.lower[2] + root.upper[2]) / 2])
                let size = (root.upper - root.lower).length
                let base = nodes.count / 2
                let first = solids.count / 6
                for node in solid.hierarchy.nodes {
                    let (link, count) =
                        switch node.content {
                        case .leaf(let positions): (first &+ positions.lowerBound, positions.count)
                        case .branch(let far): (base &+ far, 0)
                        }
                    let slack = Float(size) * 1e-6
                    let lower = row(node.box.lower - centre, Float(link)) - SIMD4(slack, slack, slack, 0)
                    let upper = row(node.box.upper - centre, Float(count)) + SIMD4(slack, slack, slack, 0)
                    nodes.append(lower)
                    nodes.append(upper)
                }
                var links = [Int](repeating: -1, count: own.count)
                for (position, primitive) in solid.hierarchy.order.enumerated() {
                    if primitive >= 0, primitive < links.count, let surface = own.element(at: primitive), let normals = solid.normals.element(at: primitive) {
                        links[primitive] = first &+ position
                        for side in (0..<3) { solids.append(row(surface.corners.places[side] - centre)) }
                        for side in (0..<3) { solids.append(row(normals[side])) }
                    }
                }
                placed += links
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
            for ((triangle, surface), link) in zip(zip(stage.glass, stage.surfaces), placed) {
                if let eye = eyes.element(at: surface.model) {
                    for side in (0..<3) { glass.rows.append(corner(triangle[side], surface.corners.divisors[side])) }
                    for side in (0..<3) {
                        let last = side == 0 ? Float(surface.model) : (side == 1 ? Float(link) : 0)
                        glass.rows.append(row(turned(surface.corners.normals[side], eye), last))
                    }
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
                    shadowed = Swift.max(shadowed, (shadow.offset[0].magnitude + shadow.offset[1].magnitude) * scale + fading)
                }
            }
            let grown = Picture.Renderer.CPU.Box.held(Swift.min(shadowed, 4096).rounded(.down)) + 2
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
                reach: Picture.Renderer.CPU.Box.pixels(Swift.min(soft, 4096)) + 2
            )
        }
    }

    extension Picture.Renderer.CPU.Lens {
        func rows(around centre: Vector<3, Double>, from box: Picture.Renderer.CPU.Box) -> [SIMD4<Float>] {
            guard let viewport else { return [.zero, .zero, .zero] }
            let clip = projection.coefficients
            func moved(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
                let point = viewport.point(Point(x: x, y: y))
                return (map.applied(to: Vector([point.x, point.y]))[0] - Double(box.left), map.applied(to: Vector([point.x, point.y]))[1] - Double(box.top))
            }
            let (origin, right, up) = (moved(0, 0), moved(1, 0), moved(0, 1))
            func row(_ across: Double, _ along: Double, _ still: Double) -> SIMD4<Float> {
                func entry(_ column: Finite.Ordinal<4>) -> Double { across * clip[0][column] + along * clip[1][column] + still * clip[3][column] }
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
