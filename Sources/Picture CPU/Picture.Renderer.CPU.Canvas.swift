#if CPU
    import Numeric
    package import Picture
    import Standard_Library_Extensions

    extension Picture.Renderer.CPU {
        package struct Canvas {
            package let box: Box
            package private(set) var pixels: [Picture.Pixel]

            package init(box: Box, pixels: [Picture.Pixel]) throws(Picture.Renderer.Error) {
                guard pixels.count == box.area else { throw .unsupported }
                self.box = box
                self.pixels = pixels
            }

            package init(_ box: Box, repeating pixel: Picture.Pixel) {
                self.box = box
                self.pixels = [Picture.Pixel](repeating: pixel, count: Swift.max(box.area, 0))
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        package init(_ raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) {
            try self.init(
                box: Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: raster.width), bottom: Int(clamping: raster.height)),
                pixels: raster.pixels
            )
        }

        package var raster: Raster<Picture.Pixel> {
            do throws(Raster<Picture.Pixel>.Error) {
                return try Raster(width: Cardinal(box.width.magnitude), height: Cardinal(box.height.magnitude), pixels: pixels)
            } catch {
                preconditionFailure("A canvas holds one pixel for each pixel of its box")
            }
        }

        init(_ box: Picture.Renderer.CPU.Box, _ pixel: (_ x: Double, _ y: Double) -> Picture.Pixel) {
            self.init(box, repeating: .transparent)
            update(box) { x, y, _ in pixel(Double(x) + 0.5, Double(y) + 0.5) }
        }

        init(
            _ box: Picture.Renderer.CPU.Box,
            making make: () -> (_ x: Double, _ y: Double) -> Picture.Pixel
        ) {
            self.init(box, repeating: .transparent)
            update(
                box,
                making: {
                    let pixel = make()
                    return { x, y, _ in pixel(Double(x) + 0.5, Double(y) + 0.5) }
                }
            )
        }

        mutating func shared(_ body: (Pixels) -> Void) {
            pixels.withUnsafeMutableBufferPointer { buffer in
                guard !buffer.isEmpty, let base = buffer.baseAddress else { return }
                unsafe body(Pixels(base: base))
            }
        }

        mutating func update(
            _ area: Picture.Renderer.CPU.Box,
            _ pixel: (_ x: Int, _ y: Int, _ old: Picture.Pixel) -> Picture.Pixel
        ) {
            withoutActuallyEscaping(pixel) { pixel in
                update(area, making: { pixel })
            }
        }

        mutating func update(
            _ area: Picture.Renderer.CPU.Box,
            making make: () -> (_ x: Int, _ y: Int, _ old: Picture.Pixel) -> Picture.Pixel
        ) {
            let area = area.intersection(box)
            let box = self.box
            let pixel = make()
            unsafe shared { shared in
                var y = area.top
                while y < area.bottom {
                    var x = area.left
                    var index = box.index(x, y)
                    while x < area.right {
                        unsafe shared[index] = pixel(x, y, unsafe shared[index])
                        x += 1
                        index &+= 1
                    }
                    y += 1
                }
            }
        }

        mutating func rows(
            _ area: Picture.Renderer.CPU.Box,
            _ body: (_ y: Int, _ area: Picture.Renderer.CPU.Box, _ pixels: Pixels, _ start: Int) -> Void
        ) {
            let area = area.intersection(box)
            let box = self.box
            unsafe shared { shared in
                var y = area.top
                while y < area.bottom {
                    unsafe body(y, area, shared, box.index(area.left, y))
                    y += 1
                }
            }
        }

        mutating func copy(_ other: Self) {
            other.pixels.withUnsafeBufferPointer { source in
                guard !source.isEmpty, let source = source.baseAddress else { return }
                unsafe rows(other.box) { y, area, pixels, start in
                    let shift = other.box.index(area.left, y) &- start
                    var index = start
                    while index < start &+ area.width {
                        unsafe pixels[index] = unsafe source[index &+ shift]
                        index &+= 1
                    }
                }
            }
        }

        subscript(x: Int, y: Int) -> Picture.Pixel {
            guard box.contains(x, y), let pixel = pixels.element(at: box.index(x, y)) else { return .transparent }
            return pixel
        }

        static func sample(
            _ raster: Raster<Picture.Pixel>,
            _ box: Picture.Renderer.CPU.Box,
            _ x: Double,
            _ y: Double,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) -> Picture.Pixel {
            guard x.isFinite, y.isFinite, box.area > 0 else { return .transparent }
            let point = Point<2, Double>(x: x - Double(box.left), y: y - Double(box.top))
            return raster.sample(at: point, .bilinear, edge: edge) { from, to, parameter in
                from.interpolated(to: to, at: Float(parameter))
            } ?? .transparent
        }

        package static func coverage(
            of path: Picture.Plane.Path,
            rule: Direction::Direction.Winding.Rule,
            in box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> [Float] {
            let moved = path.transformed(by: .translation(Vector([-Double(box.left), -Double(box.top)])))
            let coverage: Raster<Float>?
            do throws(Picture.Plane.Path.Error) {
                coverage = try Raster<Float>.coverage(of: moved, rule: rule, in: box.region, tolerance: .quantized(Picture.Renderer.CPU.tolerance))
            } catch {
                throw .path(error)
            }
            guard let coverage else { throw .unsupported }
            return coverage.pixels
        }

        package static func bounds(of path: Picture.Plane.Path) -> Picture.Renderer.CPU.Box {
            guard let rectangle = path.boundingBox else { return .empty }
            return Picture.Renderer.CPU.Box(rectangle, .identity).expanded(1, 1)
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        package mutating func draw(_ picture: Picture, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            let plan = try Picture.Renderer.Plan(picture, transform: state.transform, studio: state.studio, over: box, given: state.mask?.box)
            try run(plan, given: state.mask, beneath: state.beneath)
        }

        mutating func draw(_ shape: Picture.Shape, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            let paints = try Self.paints(of: shape, state)
            guard let inverse = state.inverse else { return }
            for (path, rule, paint) in paints {
                try self.paint(path, rule, paint, inverse, state)
            }
        }

        package static func paints(
            of shape: Picture.Shape,
            _ state: Picture.Renderer.CPU.State
        ) throws(Picture.Renderer.Error) -> [(path: Picture.Plane.Path, rule: Direction::Direction.Winding.Rule, paint: Picture.Paint)] {
            var outline: Picture.Plane.Path?
            if let stroke = shape.stroke {
                let stretch = Picture.Renderer.CPU.stretch(state.transform)
                let tolerance = stretch > 0 && stretch.isFinite ? Picture.Renderer.CPU.tolerance / stretch : Picture.Renderer.CPU.tolerance
                do throws(Picture.Plane.Path.Error) {
                    outline = try stroke.outline(of: shape.path, tolerance: .quantized(tolerance))
                } catch {
                    throw .path(error)
                }
            }
            guard state.inverse != nil else { return [] }
            var paints: [(path: Picture.Plane.Path, rule: Direction::Direction.Winding.Rule, paint: Picture.Paint)] = []
            if let fill = shape.fill {
                paints.append((shape.path.transformed(by: state.transform), fill.rule, fill.paint))
            }
            if let stroke = shape.stroke, let outline {
                paints.append((outline.transformed(by: state.transform), .nonzero, stroke.paint))
            }
            return paints
        }

        mutating func paint(
            _ path: Picture.Plane.Path,
            _ rule: Direction::Direction.Winding.Rule,
            _ paint: Picture.Paint,
            _ inverse: Picture.Transform,
            _ state: Picture.Renderer.CPU.State
        ) throws(Picture.Renderer.Error) {
            let area = Self.bounds(of: path).intersection(state.reach(in: box))
            guard area.area > 0 else { return }
            let shape = Picture.Renderer.CPU.Mask(box: area, values: try Self.coverage(of: path, rule: rule, in: area))
            let map = inverse
            let clip = state.mask
            unsafe Picture.Renderer.CPU.Mask.reading(shape) { shape in
                unsafe Picture.Renderer.CPU.Mask.reading(clip) { clip in
                    @inline(__always)
                    func painted(_ source: (_ x: Double, _ y: Double) -> Picture.Pixel) {
                        unsafe rows(area) { y, area, pixels, start in
                            let covered = unsafe shape.row(y)
                            let shares = unsafe clip.row(y)
                            let centre = Double(y) + 0.5
                            var index = start
                            var x = area.left
                            while x < area.right {
                                if let share = unsafe covered.share(x), share > 0 {
                                    let old = unsafe pixels[index]
                                    let pixel = source(Double(x) + 0.5, centre).composited(over: old, coverage: share)
                                    unsafe pixels[index] = Picture.Renderer.CPU.limited(old, pixel, unsafe shares.share(x))
                                }
                                x += 1
                                index &+= 1
                            }
                        }
                    }
                    switch paint {
                    case .solid(let color):
                        let pixel = color.pixel
                        painted { _, _ in pixel }

                    case .linear(let linear):
                        let ramp = Picture.Gradient.Ramp(linear.gradient)
                        let start = (linear.start[0], linear.start[1])
                        let across = linear.end[0] - linear.start[0]
                        let down = linear.end[1] - linear.start[1]
                        let length = across * across + down * down
                        guard length > 0 else {
                            let pixel = ramp.pixel(at: Float(0.0))
                            painted { _, _ in pixel }
                            return
                        }
                        painted { x, y in
                            let mapped = map.applied(to: Vector([x, y]))
                            let point = (mapped[0], mapped[1])
                            return ramp.pixel(at: Float(((point.0 - start.0) * across + (point.1 - start.1) * down) / length))
                        }

                    case .radial(let radial):
                        let ramp = Picture.Gradient.Ramp(radial.gradient)
                        let radius = radial.radius
                        guard radius > 0 else {
                            let pixel = ramp.pixel(at: Float(0.0))
                            painted { _, _ in pixel }
                            return
                        }
                        let centre = (radial.center[0], radial.center[1])
                        painted { x, y in
                            let mapped = map.applied(to: Vector([x, y]))
                            let across = mapped[0] - centre.0
                            let down = mapped[1] - centre.1
                            return ramp.pixel(at: Float((across * across + down * down).squareRoot() / radius))
                        }

                    case .image(let image):
                        let sampler = Picture.Image.Sampler(image)
                        painted { x, y in sampler.pixel(at: Picture.Renderer.CPU.point(map, x, y)) }
                    }
                }
            }
        }

        package static func inner(
            _ group: Picture.Group,
            _ state: Picture.Renderer.CPU.State,
            in box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.CPU.State {
            var inner = Picture.Renderer.CPU.State(
                transform: state.transform.multiplied(by: group.transform),
                mask: state.mask,
                studio: group.studio ?? state.studio,
                beneath: state.beneath
            )
            if let clip = group.clip {
                let path = clip.path.transformed(by: inner.transform)
                let area = Self.bounds(of: path).intersection(state.reach(in: box))
                inner.mask = try Picture.Renderer.CPU.Mask(Picture.Renderer.Plan.Clip(path: path, rule: clip.rule, area: area, outer: .none), within: state.mask)
            }
            return inner
        }

        mutating func put(
            _ sheet: Self,
            of layer: Picture.Layer,
            over visit: Picture.Renderer.CPU.Box,
            within mask: Picture.Renderer.CPU.Mask?
        ) {
            let opacity = layer.opacity
            let common = layer.blend == .normal && (layer.operator == .sourceOver || layer.operator == .lighter)
            let lighter = layer.operator == .lighter
            let inside = sheet.box
            sheet.pixels.withUnsafeBufferPointer { above in
                unsafe Picture.Renderer.CPU.Mask.reading(mask) { clip in
                    unsafe rows(visit) { y, area, pixels, start in
                        let shares = unsafe clip.row(y)
                        let line = y >= inside.top && y < inside.bottom ? unsafe above.baseAddress.map { unsafe $0 + inside.index(inside.left, y) } : nil
                        var index = start
                        var x = area.left
                        while x < area.right {
                            let old = unsafe pixels[index]
                            let pixel = if let line = unsafe line, x >= inside.left, x < inside.right { unsafe line[x &- inside.left] } else { Picture.Pixel.transparent }
                            let put: Picture.Pixel
                            if common {
                                if lighter {
                                    let added = pixel.composited(over: old, operator: .lighter, blend: .normal, coverage: opacity)
                                    put = added.alpha > 1 ? Picture.Pixel(color: added.color, alpha: 1) : added
                                } else {
                                    put = pixel.composited(over: old, operator: .sourceOver, blend: .normal, coverage: opacity)
                                }
                            } else {
                                put = layer.composited(pixel, over: old)
                            }
                            unsafe pixels[index] = Picture.Renderer.CPU.limited(old, put, unsafe shares.share(x))
                            x += 1
                            index &+= 1
                        }
                    }
                }
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        func seen(over area: Picture.Renderer.CPU.Box, _ state: Picture.Renderer.CPU.State) -> Self {
            guard let outermost = state.beneath.last else { return self }
            let area = area.intersection(outermost.box)
            let between = [Self](state.beneath.dropLast().reversed())
            let top = self
            var seen = Self(area, repeating: .transparent)
            seen.update(area) { column, row, _ in
                var pixel = outermost[column, row]
                for sheet in between { pixel = sheet[column, row].composited(over: pixel) }
                return top[column, row].composited(over: pixel)
            }
            return seen
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        package static func bounds(of picture: Picture, _ transform: Picture.Transform) -> Picture.Renderer.CPU.Box? {
            var total = Picture.Renderer.CPU.Box.empty
            for element in picture.elements {
                guard let box = bounds(of: element, transform) else { return nil }
                total = total.union(box)
            }
            return total
        }

        package static func bounds(of element: Picture.Element, _ transform: Picture.Transform) -> Picture.Renderer.CPU.Box? {
            switch element {
            case .shape(let shape):
                guard let rectangle = shape.path.boundingBox else { return .empty }
                var reach = 0.0
                if let pen = shape.stroke?.pen {
                    var factor = pen.cap == .square ? 2.0.squareRoot() : 1
                    if case .miter(let limit) = pen.join { factor = Swift.max(factor, limit.value) }
                    reach = pen.width.underlying / 2 * factor
                }
                guard reach.isFinite else { return nil }
                let grown = Picture.Plane.Rectangle(
                    llx: .quantized(rectangle.llx.underlying - reach),
                    lly: .quantized(rectangle.lly.underlying - reach),
                    urx: .quantized(rectangle.urx.underlying + reach),
                    ury: .quantized(rectangle.ury.underlying + reach)
                )
                return Picture.Renderer.CPU.Box(grown, transform).expanded(1, 1)

            case .sprites(let sprites):
                var total = Picture.Renderer.CPU.Box.empty
                for sprite in sprites.sprites where sprite.radius > 0 {
                    let square = Picture.Plane.Rectangle(
                        llx: .quantized(sprite.center[0] - sprite.radius),
                        lly: .quantized(sprite.center[1] - sprite.radius),
                        urx: .quantized(sprite.center[0] + sprite.radius),
                        ury: .quantized(sprite.center[1] + sprite.radius)
                    )
                    total = total.union(Picture.Renderer.CPU.Box(square, transform).expanded(1, 1))
                }
                return total

            case .scene:
                return nil

            case .pane(let pane):
                return Picture.Renderer.CPU.Slab.bounds(of: pane, transform)

            case .group(let group):
                let inner = transform.multiplied(by: group.transform)
                let content = bounds(of: group.content, inner)
                guard let clip = group.clip else { return content }
                let around = bounds(of: clip.path.transformed(by: inner))
                guard let content else { return around }
                return content.intersection(around)

            case .layer(let layer):
                let steps: [Picture.Renderer.CPU.Step]?
                do throws(Picture.Renderer.Error) {
                    steps = try Picture.Renderer.CPU.Sheet.steps(layer, transform)
                } catch {
                    return nil
                }
                guard let steps else { return .empty }
                var box = bounds(of: layer.content, transform)
                for step in steps { box = step.support(box) }
                return box
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        mutating func draw(_ pane: Picture.Glass.Pane, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            guard let inverse = state.inverse else { return }
            let transform = state.transform
            let determinant = transform.linear.determinant.magnitude
            let scale = determinant.squareRoot()
            guard scale > 0, scale.isFinite, let rectangle = pane.region.boundingBox else { return }
            let reach = state.reach(in: box)
            let inside = Picture.Renderer.CPU.Box(rectangle, transform).expanded(1, 1).intersection(reach)
            let margin = Picture.Renderer.CPU.Box.pixels(Picture.Renderer.CPU.Slab.reach(of: pane, scale: scale) * scale) + 2
            let spread = margin + Swift.min(Picture.Renderer.CPU.Box.pixels(4 * pane.glass.frost * scale), 4096)
            let before = inside.area > 0 ? seen(over: inside.expanded(spread, spread), state) : self
            let region = pane.region
            let outer = Picture.Renderer.CPU.Slab.bounds(of: pane, transform).intersection(reach)
            let coarse = Picture.Renderer.CPU.Slab.Coarse(region, over: outer, inverse, scale: scale)

            for shadow in pane.shadows where shadow.color.alpha > 0 {
                let area = outer
                let color = shadow.color.with(alpha: 1).pixel
                let strength = shadow.color.alpha
                let shift = (shadow.offset[0].magnitude + shadow.offset[1].magnitude) * scale
                let far = 8 * Swift.max(shadow.softness, 0) * scale
                update(
                    area,
                    making: {
                        let region = Picture.Renderer.CPU.Slab.unshared(region)
                        return { x, y, old in
                            let bound = coarse.bound(x, y)
                            guard bound.upper > -(shift + 1.5), bound.lower < shift + far + 1 else { return old }
                            let point = Picture.Renderer.CPU.point(inverse, Double(x) + 0.5, Double(y) + 0.5)
                            let moved = Picture.Plane.Point<2>([point[0] - shadow.offset[0], point[1] - shadow.offset[1]])
                            let share = Float(shadow.share(at: region.distance(to: moved))) * strength
                            guard share > 0 else { return old }
                            return Picture.Renderer.CPU.limited(old, color.composited(over: old, coverage: share), state.share(x, y))
                        }
                    }
                )
            }
            guard inside.area > 0 else { return }

            let deviation = pane.glass.frost * scale
            let frost = try Picture.Renderer.CPU.Frost(before, over: inside.expanded(margin, margin).intersection(before.box), deviation: deviation)
            let shading = Picture.Glass.Shading(pane.glass, studio: state.studio)
            let linear = (transform[0, 0], transform[0, 1], transform[1, 0], transform[1, 1])
            let boundaryPixels = pane.boundary * scale
            let thickness = pane.thickness
            let indices = pane.glass.body.map(Picture.Renderer.CPU.Spectra.Indices.init)

            func place(_ x: Double, _ y: Double, _ offset: Vector<2, Double>) -> (x: Double, y: Double) {
                (x + linear.0 * offset[0] + linear.1 * offset[1], y + linear.2 * offset[0] + linear.3 * offset[1])
            }

            func glass(_ pane: Picture.Glass.Pane, _ x: Double, _ y: Double, _ point: Picture.Plane.Point<2>, _ sample: Picture.Plane.Region.Sample) -> Picture.Pixel {
                let passage = Picture.Glass.Pane.Passage(through: pane, at: point, for: sample)
                let frosting = Picture.Glass.frosting(facing: passage.entry.normal)
                guard let indices else {
                    let at = place(x, y, pane.glass.offset(for: passage.entry.normal))
                    return shading.pixel(over: frost.read(at.x, at.y, frosting: frosting))
                }
                return Picture.Renderer.CPU.Spectra.traced(indices, at: (x, y)) { index in
                    var gather = Picture.Renderer.CPU.Gather()
                    Picture.Glass.Trace.run(entering: passage.entry, along: Picture.Glass.Pane.Passage.sight, index: index, next: passage.next) { leaf in
                        let read = passage.offset(of: leaf).map { place(x, y, $0) }
                        Picture.Renderer.CPU.Gather.leaf(leaf, read: read, thickness: thickness, shading: shading, sample: { frost.read($0, $1, frosting: frosting) }, into: &gather)
                    }
                    return gather
                } placed: { gather, place in
                    gather.moved(to: place, shading: shading) { frost.read($0, $1, frosting: frosting) }
                }
            }

            var levelLeaves: [Picture.Glass.Trace.Leaf] = []
            let level = Picture.Plane.Circle(center: .init([0, 0]), radius: 1e9)
            if let index = pane.glass.body?.index {
                let slab = Picture.Glass.Pane(
                    .ball(level),
                    glass: pane.glass,
                    thickness: thickness,
                    boundary: pane.boundary,
                    profile: pane.profile,
                    distance: pane.distance
                )
                let open = Picture.Glass.Pane.Passage(pane: slab, entry: .init(point: Vector([0, 0, thickness]), normal: Vector([0, 0, 1]), distance: 0))
                Picture.Glass.Trace.run(entering: open.entry, along: Picture.Glass.Pane.Passage.sight, index: index, next: open.next) { levelLeaves.append($0) }
            }
            let leaves = levelLeaves

            update(
                inside,
                making: {
                    var pane = pane
                    pane.region = Picture.Renderer.CPU.Slab.unshared(region)
                    let region = pane.region
                    return { x, y, old in
                        let bound = coarse.bound(x, y)
                        guard bound.lower < 1.5 else { return old }
                        let cx = Double(x) + 0.5
                        let cy = Double(y) + 0.5
                        if bound.upper < -(boundaryPixels + 1.5) {
                            let read = frost.read(cx, cy)
                            guard pane.glass.body != nil else { return Picture.Renderer.CPU.limited(old, shading.pixel(over: read), state.share(x, y)) }
                            var gather = Picture.Renderer.CPU.Gather()
                            for leaf in leaves {
                                Picture.Renderer.CPU.Gather.leaf(leaf, read: (cx, cy), thickness: thickness, shading: shading, sample: { _, _ in read }, into: &gather)
                            }
                            return Picture.Renderer.CPU.limited(old, gather.pixel, state.share(x, y))
                        }
                        let centrePoint = Picture.Renderer.CPU.point(inverse, cx, cy)
                        let centre = region.sample(at: centrePoint)
                        let depth = -centre.distance * scale
                        guard depth > -1.5 else { return old }
                        let samples = depth < 1.5 ? 3 : (depth < boundaryPixels * 0.4 ? 2 : 1)
                        guard samples > 1 else { return Picture.Renderer.CPU.limited(old, glass(pane, cx, cy, centrePoint, centre), state.share(x, y)) }
                        var sum = SIMD4<Float>.zero
                        var first = old
                        var uniform = true
                        var count = 0
                        var row = 0
                        while row < samples {
                            var column = 0
                            while column < samples {
                                let sx = Double(x) + (Double(column) + 0.5) / Double(samples)
                                let sy = Double(y) + (Double(row) + 0.5) / Double(samples)
                                let point = Picture.Renderer.CPU.point(inverse, sx, sy)
                                let sample = region.sample(at: point)
                                let value = sample.distance > 0 ? old : glass(pane, sx, sy, point, sample)
                                sum += Picture.Renderer.CPU.components(value)
                                if count == 0 { first = value } else { uniform = uniform && value == first }
                                count += 1
                                column += 1
                            }
                            row += 1
                        }
                        let pixel = uniform ? first : Picture.Renderer.CPU.mean(sum, of: count)
                        return Picture.Renderer.CPU.limited(old, pixel, state.share(x, y))
                    }
                }
            )
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        mutating func draw(_ sprites: Picture.Sprites, _ state: Picture.Renderer.CPU.State) {
            guard let inverse = state.inverse else { return }
            let tiles = Picture.Renderer.CPU.Tiles(sprites, state.transform, over: state.reach(in: box))
            let map = inverse
            let profile = sprites.profile
            let box = self.box
            unsafe Picture.Renderer.CPU.Mask.reading(state.mask) { clip in
                unsafe shared { shared in
                    for position in tiles.lists.indices {
                        tiles.lists[position].withUnsafeBufferPointer { list in
                            guard !list.isEmpty else { return }
                            let tile = tiles.tile(position)
                            var y = tile.top
                            while y < tile.bottom {
                                let shares = unsafe clip.row(y)
                                let centre = Double(y) + 0.5
                                var x = tile.left
                                while x < tile.right {
                                    let across = Double(x) + 0.5
                                    let mapped = map.applied(to: Vector([across, centre]))
                                    let light = unsafe Picture.Renderer.CPU.Tiles.light(list, profile, at: mapped[0], mapped[1])
                                    if light != .transparent {
                                        let index = box.index(x, y)
                                        let old = unsafe shared[index]
                                        unsafe shared[index] = Picture.Renderer.CPU.limited(old, Picture.Sprites.composited(light, over: old), unsafe shares.share(x))
                                    }
                                    x += 1
                                }
                                y += 1
                            }
                        }
                    }
                }
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        mutating func draw(_ scene: Picture.Scene, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            let samples = Picture.Renderer.CPU.samples
            let stage = Picture.Renderer.CPU.Stage(scene, state.transform, samples: samples)
            let area = stage.bounds.intersection(state.reach(in: box))
            guard area.area > 0 else { return }
            let upper = scene.camera.projection.depth.range.upperBound
            let haze = scene.haze.map { haze in (haze: haze, pixel: haze.color.pixel, camera: scene.camera) }
            let opaque = Picture.Renderer.CPU.Stage.tiles(stage.opaque, over: area)
            let shaded = stage.lights.contains { $0 != nil }
            unsafe tiles(opaque) { shared, box, part in
                let (tile, numbers) = part
                guard !numbers.isEmpty else { return }
                let hits = Samples(shaded ? Picture.Renderer.CPU.Stage.hits(stage.opaque, numbers, in: tile, samples: samples) : [], over: tile)
                let nearest = Samples(
                    shaded
                        ? hits.values.map { Picture.Renderer.CPU.Hit.Nearest(triangle: $0.triangle, depth: $0.depth) }
                        : Picture.Renderer.CPU.Stage.nearest(stage.opaque, numbers, in: tile, samples: samples),
                    over: tile
                )
                unsafe Self.visit(shared, box, tile) { row, column -> (triangle: Int, depth: Double, color: Picture.Pixel)? in
                    guard let hit = nearest[row, column], hit.depth <= upper, let color = stage.colors.element(at: hit.triangle) else { return nil }
                    return (hit.triangle, hit.depth, color)
                } value: { hit, _, _, row, column, _, old in
                    var color = hit.color
                    if let weights = hits[row, column]?.weights, let light = stage.lights.element(at: hit.triangle).flatMap({ $0 }), let ramp = stage.ramps.element(at: light.ramp) {
                        color = light.pixel(weights, ramp)
                    }
                    guard let haze else { return color.composited(over: old) }
                    let distance: Double = if let near = haze.camera.distance(at: hit.depth) { near } else { .infinity }
                    let share = haze.haze.share(at: distance)
                    guard share > 0 else { return color.composited(over: old) }
                    return color.interpolated(to: haze.pixel, at: Float(share)).composited(over: old)
                } finish: { x, y, old, mean in
                    Picture.Renderer.CPU.limited(old, mean, state.share(x, y))
                }
            }
            guard !stage.glass.isEmpty else { return }
            let scale = state.transform.linear.determinant.magnitude.squareRoot()
            let frosted = Swift.min(Picture.Renderer.CPU.Box.pixels(4 * stage.surfaces.reduce(0) { Swift.max($0, $1.glass.frost) } * scale), 4096)
            let reach = Swift.max(area.width, area.height) / 2 + frosted
            let before = seen(over: area.expanded(reach, reach), state)
            let around = area.expanded(Swift.max(area.width, area.height) / 2, Swift.max(area.width, area.height) / 2).intersection(before.box)
            var frosts: [Double: Picture.Renderer.CPU.Frost] = [:]
            for surface in stage.surfaces {
                let level = surface.glass.frost
                guard !level.isNaN, frosts[level] == nil else { continue }
                frosts[level] = try Picture.Renderer.CPU.Frost(before, over: around, deviation: level * scale)
            }
            let glass = Picture.Renderer.CPU.Stage.tiles(stage.glass, over: area)
            let shadows = scene.shadows
            var reachOfShadows = 0.0
            var fading = 0.0
            for shadow in shadows {
                reachOfShadows = Swift.max(reachOfShadows, (shadow.offset[0].magnitude + shadow.offset[1].magnitude + 4 * Swift.max(shadow.softness, 0)) * scale)
                fading = Swift.max(fading, 4 * Swift.max(shadow.softness, 0) * scale)
            }
            let outlined =
                shadows.isEmpty
                ? nil
                : Self.silhouette(
                    stage,
                    glass: glass,
                    opaque: opaque,
                    over: area.expanded(Picture.Renderer.CPU.Box.pixels(reachOfShadows) + 2, Picture.Renderer.CPU.Box.pixels(reachOfShadows) + 2).intersection(state.reach(in: box)),
                    upper: upper,
                    reach: Swift.min(Picture.Renderer.CPU.Box.pixels(fading), 4096) + 2
                )
            if let outlined {
                for shadow in shadows where shadow.color.alpha > 0 {
                    let color = shadow.color.with(alpha: 1).pixel
                    let strength = shadow.color.alpha
                    let across = state.transform[0, 0] * shadow.offset[0] + state.transform[0, 1] * shadow.offset[1]
                    let down = state.transform[1, 0] * shadow.offset[0] + state.transform[1, 1] * shadow.offset[1]
                    update(outlined.box) { x, y, old in
                        let distance = outlined.distance(Double(x) + 0.5 - across, Double(y) + 0.5 - down)
                        guard distance.isFinite else { return old }
                        let share = Float(shadow.share(at: distance / scale)) * strength
                        guard share > 0 else { return old }
                        return Picture.Renderer.CPU.limited(old, color.composited(over: old, coverage: share), state.share(x, y))
                    }
                }
            }
            let linear = state.transform
            let lens = Picture.Renderer.CPU.Lens(scene, state.transform)
            let surfaces = Dictionary(grouping: stage.surfaces, by: \.model)
            let glazings = zip(scene.models.indices, scene.models).map { number, model in
                Glazing(model, surfaces[number] ?? [], frosts, studio: state.studio, eye: scene.camera.eye(of: model.transform), lens: lens, scale: scale)
            }
            let facets = stage.surfaces.map { (corners: $0.corners, model: $0.model) }
            unsafe tiles(zip(glass, opaque)) { shared, box, part in
                let ((tile, numbers), (_, covers)) = part
                guard !numbers.isEmpty else { return }
                let hits = Samples(Picture.Renderer.CPU.Stage.hits(stage.glass, numbers, in: tile, samples: samples), over: tile)
                let nearest = Samples(Picture.Renderer.CPU.Stage.nearest(stage.opaque, covers, in: tile, samples: samples), over: tile)
                func bent(_ row: Int, _ column: Int) -> (model: Int, normal: Vector<3, Double>)? {
                    guard let hit = hits[row, column], let facet = facets.element(at: hit.triangle) else { return nil }
                    let normal = facet.corners.normal(hit.weights)
                    let length = normal.length
                    guard length > 0 else { return nil }
                    return (facet.model, normal.scaled(by: 1 / length))
                }
                unsafe Self.visit(shared, box, tile) { row, column in
                    guard let first = bent(row, column) else { return false }
                    let last = Picture.Renderer.CPU.samples - 1
                    for (down, across) in [(0, last), (last, 0), (last, last)] {
                        guard let other = bent(row &+ down, column &+ across), other.model == first.model,
                            other.normal.dot(first.normal) >= Picture.Renderer.CPU.Canvas.smooth
                        else { return false }
                    }
                    return true
                } taken: { row, column -> (weights: InlineArray<3, Double>, surface: Picture.Renderer.CPU.Surface.Corners, glazing: Glazing)? in
                    guard let hit = hits[row, column], hit.depth <= upper, let facet = facets.element(at: hit.triangle), let glazing = glazings.element(at: facet.model) else { return nil }
                    if let cover = nearest[row, column], cover.depth <= hit.depth { return nil }
                    return (hit.weights, facet.corners, glazing)
                } value: { hit, x, y, row, column, centred, _ in
                    let (surface, glazing) = (hit.surface, hit.glazing)
                    let normal = Picture.Scene.Camera.direction(surface.normal(hit.weights), through: glazing.eye)
                    let shading = glazing.shading
                    let frost = glazing.frost
                    let frosting = Picture.Glass.frosting(facing: normal)
                    let sampleX = Double(x) + (centred ? 0.5 : (Double(column % Picture.Renderer.CPU.samples) + 0.5) / Double(samples))
                    let sampleY = Double(y) + (centred ? 0.5 : (Double(row % Picture.Renderer.CPU.samples) + 0.5) / Double(samples))
                    func read(_ x: Double, _ y: Double) -> Picture.Pixel {
                        frost?.read(x, y, frosting: frosting) ?? .transparent
                    }
                    if let (solid, spectra, measure) = glazing.bulk {
                        let place = surface.place(hit.weights)
                        let sight = lens.sight(through: place)
                        let own = lens.raster(of: place)
                        let entry = Picture.Glass.Trace.Interface(point: place, normal: normal, distance: 0)
                        func drawn(_ leaf: Picture.Glass.Trace.Leaf) -> (x: Double, y: Double)? {
                            guard leaf.direction[2] < 0, let own else { return nil }
                            let reach = Swift.max((measure.plane - leaf.origin[2]) / leaf.direction[2], 0)
                            let end = Vector<3, Double>([leaf.origin[0] + leaf.direction[0] * reach, leaf.origin[1] + leaf.direction[1] * reach, leaf.origin[2] + leaf.direction[2] * reach])
                            guard let there = lens.raster(of: end) else { return nil }
                            return (sampleX + there.x - own.x, sampleY + there.y - own.y)
                        }
                        return Picture.Renderer.CPU.Spectra.traced(spectra, at: (sampleX, sampleY)) { index in
                            var gather = Picture.Renderer.CPU.Gather()
                            Picture.Glass.Trace.run(entering: entry, along: sight, index: index, next: solid.next) { leaf in
                                Picture.Renderer.CPU.Gather.leaf(leaf, read: drawn(leaf), thickness: measure.thickness, shading: shading, sample: read, into: &gather)
                            }
                            return gather
                        } placed: { gather, place in
                            gather.moved(to: place, shading: shading, sample: read)
                        }
                    }
                    let offset = glazing.glass.offset(for: normal)
                    let across = linear[0, 0] * offset[0] + linear[0, 1] * offset[1]
                    let down = linear[1, 0] * offset[0] + linear[1, 1] * offset[1]
                    return shading.pixel(over: read(sampleX + across, sampleY + down))
                } finish: { x, y, old, mean in
                    Picture.Renderer.CPU.limited(old, mean, state.share(x, y))
                }
            }
        }

        static let smooth = 0.9995

        static func central(_ index: Int) -> Bool {
            index % Picture.Renderer.CPU.samples == Picture.Renderer.CPU.samples / 2
        }

        static func visit<Hit>(
            _ pixels: Picture.Renderer.CPU.Canvas.Pixels,
            _ box: Picture.Renderer.CPU.Box,
            _ tile: Picture.Renderer.CPU.Box,
            smooth: ((_ row: Int, _ column: Int) -> Bool)? = nil,
            taken: (_ row: Int, _ column: Int) -> Hit?,
            value: (_ hit: Hit, _ x: Int, _ y: Int, _ row: Int, _ column: Int, _ centred: Bool, _ old: Picture.Pixel) -> Picture.Pixel,
            finish: (_ x: Int, _ y: Int, _ old: Picture.Pixel, _ mean: Picture.Pixel) -> Picture.Pixel
        ) {
            let samples = Picture.Renderer.CPU.samples
            let thin = smooth != nil
            var y = tile.top
            while y < tile.bottom {
                let top = (y &- tile.top) &* samples
                var x = tile.left
                while x < tile.right {
                    let left = (x &- tile.left) &* samples
                    var any = false
                    var all = true
                    var point = 0
                    while point < Picture.Renderer.CPU.samples * Picture.Renderer.CPU.samples, !any || (thin && all) {
                        let hit = taken(top &+ point / Picture.Renderer.CPU.samples, left &+ point % Picture.Renderer.CPU.samples) != nil
                        any = any || hit
                        all = all && hit
                        point += 1
                    }
                    let sparse = all && smooth?(top, left) == true
                    guard any else {
                        x += 1
                        continue
                    }
                    let index = box.index(x, y)
                    let old = unsafe pixels[index]
                    var sum = SIMD4<Float>.zero
                    var first = old
                    var uniform = true
                    var changed = false
                    var count = 0
                    var row = top
                    while row < top &+ samples {
                        var column = left
                        while column < left &+ samples {
                            if sparse, !Self.central(row) || !Self.central(column) {
                                column += 1
                                continue
                            }
                            let sample = if let hit = taken(row, column) { value(hit, x, y, row, column, sparse, old) } else { old }
                            changed = changed || sample != old
                            sum += Picture.Renderer.CPU.components(sample)
                            if count == 0 { first = sample } else { uniform = uniform && sample == first }
                            count += 1
                            column &+= 1
                        }
                        row += 1
                    }
                    if changed { unsafe pixels[index] = finish(x, y, old, uniform ? first : Picture.Renderer.CPU.mean(sum, of: count)) }
                    x += 1
                }
                y += 1
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        mutating func tiles<Parts: Swift.Sequence>(
            _ parts: Parts,
            _ body: (_ pixels: Pixels, _ box: Picture.Renderer.CPU.Box, _ part: Parts.Element) -> Void
        ) {
            let box = self.box
            unsafe shared { shared in
                for part in parts { unsafe body(shared, box, part) }
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        static func silhouette(
            _ stage: Picture.Renderer.CPU.Stage,
            glass: [(tile: Picture.Renderer.CPU.Box, triangles: [Int])],
            opaque: [(tile: Picture.Renderer.CPU.Box, triangles: [Int])],
            over box: Picture.Renderer.CPU.Box,
            upper: Double,
            reach: Int
        ) -> Picture.Renderer.CPU.Silhouette {
            let fine = Picture.Renderer.CPU.Silhouette.fine
            let columns = box.width &* fine
            var inside = [Bool](repeating: false, count: Swift.max(columns &* box.height &* fine, 0))
            for ((tile, numbers), (_, covers)) in zip(glass, opaque) {
                guard !numbers.isEmpty else { continue }
                let hits = Picture.Renderer.CPU.Stage.nearest(stage.glass, numbers, in: tile, samples: fine)
                let hiding = Picture.Renderer.CPU.Stage.nearest(stage.opaque, covers, in: tile, samples: fine)
                let left = (tile.left &- box.left) &* fine
                let right = (tile.right &- box.left) &* fine
                var (x, y) = (left, (tile.top &- box.top) &* fine)
                for (hit, cover) in zip(hits, hiding) {
                    let index = y &* columns &+ x
                    if hit.triangle >= 0, hit.depth <= upper, cover.depth > hit.depth, index >= 0, index < inside.count {
                        inside[index] = true
                    }
                    x &+= 1
                    if x == right { (x, y) = (left, y &+ 1) }
                }
            }
            return Picture.Renderer.CPU.Silhouette(box, inside: inside, reach: Int32(clamping: reach))
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        package mutating func run(
            _ plan: Picture.Renderer.Plan,
            given: Picture.Renderer.CPU.Mask? = nil,
            beneath: [Self] = []
        ) throws(Picture.Renderer.Error) {
            var canvases = [0: self]
            var masks: [Int: Picture.Renderer.CPU.Mask] = [:]
            self = Self(.empty, repeating: .transparent)
            defer { if let drawn = canvases[0] { self = drawn } }

            func held<Entry>(_ list: [Entry], _ index: Int) throws(Picture.Renderer.Error) -> Entry {
                guard let entry = list.element(at: index) else { throw .unsupported }
                return entry
            }
            func mask(_ clipping: Picture.Renderer.Plan.Clipping) -> Picture.Renderer.CPU.Mask? {
                switch clipping {
                case .none: nil
                case .given: given
                case .clip(let clip): masks[clip]
                }
            }
            func state(_ index: Int, reading sheet: Int? = nil) throws(Picture.Renderer.Error) -> Picture.Renderer.CPU.State {
                let state = try held(plan.states, index)
                var under: [Self] = []
                if let sheet {
                    under = plan.beneath(sheet).compactMap { canvases[$0] } + beneath
                }
                return Picture.Renderer.CPU.State(transform: state.transform, mask: mask(state.clip), studio: state.studio, beneath: under)
            }

            for command in plan.commands {
                switch command {
                case .shape(let shape, let sheet, let index):
                    let state = try state(index)
                    try canvases[sheet]?.draw(shape, state)

                case .sprites(let sprites, let sheet, let index):
                    let state = try state(index)
                    canvases[sheet]?.draw(sprites, state)

                case .scene(let scene, let sheet, let index):
                    let state = try state(index, reading: sheet)
                    try canvases[sheet]?.draw(scene, state)

                case .pane(let pane, let sheet, let index):
                    let state = try state(index, reading: sheet)
                    try canvases[sheet]?.draw(pane, state)

                case .layer:
                    throw .unsupported

                case .clip(let index):
                    let clip = try held(plan.clips, index)
                    masks[index] = try Picture.Renderer.CPU.Mask(clip, within: mask(clip.outer))

                case .unclip(let index):
                    masks[index] = nil

                case .open(let index):
                    let sheet = try held(plan.layers, index).content
                    canvases[sheet] = Self(try held(plan.sheets, sheet).box, repeating: .transparent)

                case .step(let step):
                    guard let inverse = Picture.Renderer.CPU.State(transform: step.transform, mask: nil).inverse else { continue }
                    let made = try held(try Picture.Renderer.CPU.Step.steps(step.effect, step.transform, inverse), step.ordinal)
                    if step.from == step.to {
                        if var sheet = canvases.removeValue(forKey: step.to) {
                            made.toned(&sheet)
                            canvases[step.to] = sheet
                        }
                    } else if let sheet = canvases.removeValue(forKey: step.from) {
                        canvases[step.to] = try made.applied(to: sheet, over: try held(plan.sheets, step.to).box)
                    }

                case .composite(let index):
                    let layer = try held(plan.layers, index)
                    guard let sheet = canvases.removeValue(forKey: layer.result) else { continue }
                    let mask = mask(try held(plan.states, layer.state).clip)
                    canvases[layer.onto]?.put(sheet, of: layer.layer, over: layer.visit, within: mask)
                }
            }
        }
    }
#endif
