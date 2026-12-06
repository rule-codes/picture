import Matrix
import Numeric

extension Painter {
    /// A scene's glass over the picture as it stood after every other model.
    package struct Glazed: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let glass: Painter.Facets
        let opaque: Painter.Facets
        let models: Shader.Buffer<SIMD4<Float>>
        let solids: Painter.Solids
        let spectra: Painter.Spectra
        let lights: Painter.Lights
        let behind: Painter.Behind

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 15)
            glass = Painter.Facets(arguments, 2, stride: 6)
            opaque = Painter.Facets(arguments, 5, stride: 7)
            models = arguments[8]
            solids = Painter.Solids(nodes: arguments[9], triangles: arguments[10])
            spectra = Painter.Spectra(indices: arguments[11], weights: arguments[12], counts: arguments[13])
            lights = Painter.Lights(stage: stage, lights: arguments[14])
            behind = Painter.Behind(
                before: Painter.Sheet(arguments[16], stage.beforeBox),
                first: arguments[17],
                second: arguments[18],
                third: arguments[19],
                fourth: arguments[20],
                levels: arguments[21]
            )
        }
    }
}

extension Painter.Glazed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = stage.area.pixel(place) else { return }
        let left = Float(Int32(bitPattern: place.column))
        let top = Float(Int32(bitPattern: place.row))
        let tile = stage.tile(x, y)
        let hits = Painter.Hits(glass, tile: tile, left: left, top: top)
        let covers = Painter.Hits(opaque, tile: tile, left: left, top: top, numbers: (2, 3))
        let farthest = stage.depth.x
        var taken: UInt32 = 0
        var point: Int32 = 0
        while point < 16 {
            let depth = hits.depths[point]
            let front = covers.depths[point]
            let hidden = covers.triangles[point] >= 0 && front <= farthest && front <= depth
            if hits.triangles[point] >= 0, depth <= farthest, !hidden { taken |= 1 &<< UInt32(bitPattern: point) }
            point &+= 1
        }
        guard taken != 0 else { return }
        let sparse = taken == 0xFFFF && smooth(hits, left, top)
        canvas.update(x, y) { old in
            var sum = SIMD4<Float>.zero
            var point: Int32 = sparse ? 10 : 0
            let end: Int32 = sparse ? 11 : 16
            while point < end {
                if taken & (1 &<< UInt32(bitPattern: point)) == 0 {
                    sum += old.vector
                } else {
                    let at = Painter.Hits.point(point, left, top)
                    let seen = sparse ? (x: left + 0.5, y: top + 0.5) : at
                    sum += pixel(hits.triangles[point], at: at, seen: seen).vector
                }
                point &+= 1
            }
            return Painter.Pixel(sparse ? sum : sum / SIMD4(repeating: 16))
        }
    }

    /// The turned normal of a triangle from its shares.
    @inline(always)
    private func normal(_ triangle: Int32, _ shares: SIMD4<Float>) -> SIMD4<Float> {
        Painter.Facets.mixed(shares, glass.row(triangle, 3), glass.row(triangle, 4), glass.row(triangle, 5))
    }

    /// Whether a pixel's corners lie on one model and face nearly one way, so that its middle stands for it.
    @inline(always)
    private func smooth(_ hits: Painter.Hits, _ left: Float, _ top: Float) -> Bool {
        var one = SIMD4<Float>.zero
        var model: Int32 = -1
        var end: Int32 = 0
        while end < 4 {
            // WHY: The corners' points: 0, 3, 12 and 15.
            let point = (end & 1) &* 3 &+ (end &>> 1) &* 12
            let triangle = hits.triangles[point]
            let at = Painter.Hits.point(point, left, top)
            guard let weights = glass.weights(triangle, at.x, at.y), let shares = glass.shares(triangle, weights) else { return false }
            let mixed = normal(triangle, shares)
            let length = (mixed.x * mixed.x + mixed.y * mixed.y + mixed.z * mixed.z).squareRoot()
            let turned = SIMD4(mixed.x / length, mixed.y / length, mixed.z / length, 0)
            let own = Int32(glass.row(triangle, 3).w)
            if end == 0 {
                one = turned
                model = own
            } else if own != model || !(turned.x * one.x + turned.y * one.y + turned.z * one.z >= 0.9995) {
                return false
            }
            end &+= 1
        }
        return true
    }

    /// The glass's pixel at a point of a triangle.
    @inline(always)
    private func pixel(_ triangle: Int32, at place: (x: Float, y: Float), seen: (x: Float, y: Float)) -> Painter.Pixel {
        let third = SIMD4<Float>(repeating: 1.0 / 3)
        let weights = glass.weights(triangle, place.x, place.y) ?? third
        let shares = glass.shares(triangle, weights) ?? third
        let mixed = normal(triangle, shares)
        let size = (mixed.x * mixed.x + mixed.y * mixed.y + mixed.z * mixed.z).squareRoot()
        let normal =
            size > 0 && size.isFinite ? Vector<3, Float>([mixed.x / size, mixed.y / size, mixed.z / size]) : Vector([0, 0, 0])
        let frosting = Swift.min(Swift.max(abs(normal[2]), 0), 1).squareRoot()
        let model = Painter.Model(words: models, number: Int32(glass.row(triangle, 3).w))
        let tree = model.tree
        let level = Int32(tree.w)
        let solid = Int32(glass.row(triangle, 4).w)
        let point = Point<2, Float>(x: seen.x + Float(stage.area.left), y: seen.y + Float(stage.area.top))
        if model.body.y != 0, solid >= 0 {
            let at =
                solids.corner(solid, 0).scaled(by: shares.x) + solids.corner(solid, 1).scaled(by: shares.y)
                + solids.corner(solid, 2).scaled(by: shares.z)
            let centre = model.centre
            let eye = at + Vector([centre.x, centre.y, centre.z])
            let length = eye.length
            let sight: Vector<3, Float> =
                tree.y != 0 ? Vector([eye[0] / length, eye[1] / length, eye[2] / length]) : Vector([0, 0, -1])
            let seeing = Painter.Seeing(
                behind: behind,
                lights: lights,
                model: model,
                level: level,
                frosting: frosting,
                point: point,
                own: model.raster(at)
            )
            return spectra.pixel(seeing, entering: .init(origin: at, direction: sight, from: solid), normal: normal) { ray in
                solids.next(root: Int32(tree.x), least: tree.z, ray)
            }
        }
        return Painter.bent(model, stage, behind, level: level, frosting: frosting, normal: normal, point)
    }
}
