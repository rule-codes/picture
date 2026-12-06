#if CPU
    import Numeric
    package import Picture

    extension Picture.Renderer.CPU {
        /// Working pixels over a box of raster space: the raster itself, or a layer's sheet.
        package struct Canvas {
            package var box: Box
            package var pixels: [Picture.Pixel]

            package init(box: Box, pixels: [Picture.Pixel]) {
                self.box = box
                self.pixels = pixels
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// A canvas over a box, every pixel the same.
        package init(_ box: Picture.Renderer.CPU.Box, repeating pixel: Picture.Pixel) {
            self.init(box: box, pixels: [Picture.Pixel](repeating: pixel, count: box.area))
        }

        /// A canvas holding a raster's pixels at the raster's own place.
        package init(_ raster: Raster<Picture.Pixel>) {
            self.init(
                box: Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: raster.width), bottom: Int(clamping: raster.height)),
                pixels: raster.pixels
            )
        }

        /// The canvas as a raster of its own size, its first pixel being the box's first.
        package var raster: Raster<Picture.Pixel> {
            do throws(Raster<Picture.Pixel>.Error) {
                return try Raster(width: Cardinal(UInt(box.width)), height: Cardinal(UInt(box.height)), pixels: pixels)
            } catch {
                preconditionFailure("A canvas holds one pixel for each pixel of its box")
            }
        }

        /// A canvas over a box whose pixels are a function of their centres in raster space, band by band.
        init(_ box: Picture.Renderer.CPU.Box, _ pixel: (_ x: Double, _ y: Double) -> Picture.Pixel) {
            self.init(box, repeating: .transparent)
            update(box) { x, y, _ in pixel(Double(x) + 0.5, Double(y) + 0.5) }
        }

        /// A canvas over a box whose pixels are a function of their centres, made afresh for each band of rows by
        /// `make`, so that the function may keep what it learns along a band, such as a cache.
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

        /// Gives each pixel of an area of the canvas the value `pixel` makes of its position and its pixel as it was,
        /// band by band of rows.
        mutating func update(
            _ area: Picture.Renderer.CPU.Box,
            _ pixel: (_ x: Int, _ y: Int, _ old: Picture.Pixel) -> Picture.Pixel
        ) {
            withoutActuallyEscaping(pixel) { pixel in
                update(area, making: { pixel })
            }
        }

        /// `update(_:_:_:)` with the function made afresh for each band by `make`.
        mutating func update(
            _ area: Picture.Renderer.CPU.Box,
            making make: () -> (_ x: Int, _ y: Int, _ old: Picture.Pixel) -> Picture.Pixel
        ) {
            let area = area.intersection(box)
            guard area.area > 0 else { return }
            let box = self.box
            let band = Self.rows(across: area.width)
            let bands = (area.height + band - 1) / band
            pixels.withUnsafeMutableBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                let shared = unsafe Pixels(base: base)
                for part in (0..<bands) {
                    let pixel = make()
                    var y = area.top + part * band
                    let end = Swift.min(y + band, area.bottom)
                    while y < end {
                        var x = area.left
                        var index = box.index(x, y)
                        while x < area.right {
                            unsafe shared[index] = pixel(x, y, unsafe shared[index])
                            x += 1
                            index += 1
                        }
                        y += 1
                    }
                }
            }
        }

        /// Calls `body` for each row of an area of the canvas, in the same bands of rows as `update`, with the row,
        /// its columns in the area, the canvas's pixels and the index of the row's first pixel there. The area is
        /// cut to the canvas.
        mutating func rows(
            _ area: Picture.Renderer.CPU.Box,
            _ body: (_ y: Int, _ columns: Range<Int>, _ pixels: Pixels, _ start: Int) -> Void
        ) {
            let area = area.intersection(box)
            guard area.area > 0 else { return }
            let box = self.box
            let band = Self.rows(across: area.width)
            let bands = (area.height + band - 1) / band
            pixels.withUnsafeMutableBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                let shared = unsafe Pixels(base: base)
                for part in (0..<bands) {
                    var y = area.top + part * band
                    let end = Swift.min(y + band, area.bottom)
                    while y < end {
                        unsafe body(y, area.left..<area.right, shared, box.index(area.left, y))
                        y += 1
                    }
                }
            }
        }

        /// Copies another canvas's pixels where the two boxes overlap.
        mutating func copy(_ other: Self) {
            let common = box.intersection(other.box)
            var y = common.top
            while y < common.bottom {
                var x = common.left
                while x < common.right {
                    pixels[box.index(x, y)] = other.pixels[other.box.index(x, y)]
                    x += 1
                }
                y += 1
            }
        }

        /// The pixel at a position of raster space, transparent outside the box.
        subscript(x: Int, y: Int) -> Picture.Pixel {
            box.contains(x, y) ? pixels[box.index(x, y)] : .transparent
        }

        /// The canvas read at a point of raster space between pixel centres, transparent beyond its box.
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
            }
        }

        /// For each pixel of a box, the share of its square inside a path of raster space under a rule.
        package static func coverage(
            of path: Picture.Plane.Path,
            rule: Direction::Direction.Winding.Rule,
            in box: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> [Float] {
            let moved = path.transformed(by: .translation(Vector([-Double(box.left), -Double(box.top)])))
            do throws(Picture.Plane.Path.Error) {
                return try Raster<Float>.coverage(of: moved, rule: rule, in: box.region, tolerance: .quantized(Picture.Renderer.CPU.tolerance)).pixels
            } catch {
                throw .path(error)
            }
        }

        /// The box of whole pixels around a path of raster space, one pixel wider on every side.
        package static func bounds(of path: Picture.Plane.Path) -> Picture.Renderer.CPU.Box {
            guard let rectangle = path.boundingBox else { return .empty }
            return Picture.Renderer.CPU.Box(rectangle, .identity).expanded(1, 1)
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// Draws a picture: its plan is made, and run.
        package mutating func draw(_ picture: Picture, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            let plan = try Picture.Renderer.Plan(picture, transform: state.transform, studio: state.studio, over: box, given: state.mask?.box)
            try run(plan, given: state.mask, beneath: state.beneath)
        }

        /// Draws the fill, then the stroke.
        mutating func draw(_ shape: Picture.Shape, _ state: Picture.Renderer.CPU.State) throws(Picture.Renderer.Error) {
            let paints = try Self.paints(of: shape, state)
            guard let inverse = state.inverse else { return }
            for (path, rule, paint) in paints {
                try self.paint(path, rule, paint, inverse, state)
            }
        }

        /// What a shape puts down, in order: its fill and then its stroke's outline, each as a path of raster space
        /// with its rule and paint. None when the transform squashes the plane.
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

        /// Puts a paint over what is behind, at each pixel by the share of it a path of raster space covers.
        mutating func paint(
            _ path: Picture.Plane.Path,
            _ rule: Direction::Direction.Winding.Rule,
            _ paint: Picture.Paint,
            _ inverse: Picture.Transform,
            _ state: Picture.Renderer.CPU.State
        ) throws(Picture.Renderer.Error) {
            let area = Self.bounds(of: path).intersection(state.reach(in: box))
            guard area.area > 0 else { return }
            let coverage = try Self.coverage(of: path, rule: rule, in: area)
            let map = inverse
            let clip = state.mask
            let width = area.width
            coverage.withUnsafeBufferPointer { coverage in
                unsafe Picture.Renderer.CPU.Mask.reading(clip) { clip in
                    @inline(__always)
                    func painted(_ source: (_ x: Double, _ y: Double) -> Picture.Pixel) {
                        unsafe rows(area) { y, columns, pixels, start in
                            let shares = unsafe clip.row(y)
                            let centre = Double(y) + 0.5
                            var place = (y - area.top) * width + (columns.lowerBound - area.left)
                            var index = start
                            var x = columns.lowerBound
                            while x < columns.upperBound {
                                let share = unsafe coverage[place]
                                if share > 0 {
                                    let old = unsafe pixels[index]
                                    let pixel = source(Double(x) + 0.5, centre).composited(over: old, coverage: share)
                                    unsafe pixels[index] = Picture.Renderer.CPU.limited(old, pixel, unsafe shares.share(x))
                                }
                                x += 1
                                place += 1
                                index += 1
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

        /// Where a group's content draws on a canvas of a box: under the group's transform and studio, and with the
        /// group's clip as a mask, limited to the clips around it.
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
                var values = area.area > 0 ? try Self.coverage(of: path, rule: clip.rule, in: area) : []
                if let outer = state.mask {
                    var y = area.top
                    while y < area.bottom {
                        var x = area.left
                        while x < area.right {
                            values[area.index(x, y)] *= outer[x, y]
                            x += 1
                        }
                        y += 1
                    }
                }
                inner.mask = Picture.Renderer.CPU.Mask(box: area, values: values)
            }
            return inner
        }

        /// Puts a layer's sheet onto the canvas over the pixels its composite visits, within a clip's mask.
        mutating func put(
            _ sheet: Self,
            of layer: Picture.Layer,
            over visit: Picture.Renderer.CPU.Box,
            within mask: Picture.Renderer.CPU.Mask?
        ) {
            let opacity = layer.opacity
            let common = layer.blend == .normal && (layer.operator == .sourceOver || layer.operator == .lighter)
            let lighter = layer.operator == .lighter
            sheet.pixels.withUnsafeBufferPointer { above in
                unsafe Picture.Renderer.CPU.Mask.reading(mask) { clip in
                    unsafe rows(visit) { y, columns, pixels, start in
                        let shares = unsafe clip.row(y)
                        let held = y >= sheet.box.top && y < sheet.box.bottom
                        let first = held ? sheet.box.index(sheet.box.left, y) : 0
                        var index = start
                        var x = columns.lowerBound
                        while x < columns.upperBound {
                            let old = unsafe pixels[index]
                            let pixel = held && x >= sheet.box.left && x < sheet.box.right ? unsafe above[first + x - sheet.box.left] : .transparent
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
                            index += 1
                        }
                    }
                }
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// The picture as it stands under what is drawn next, over a box: this canvas put with `sourceOver` onto the
        /// canvases beneath it, each onto the next, as if every layer it stands in ended here at full strength and
        /// without its effects. On the raster itself that is the canvas; glass reads it, so that glass in a layer
        /// shows what lies beneath the layer and the layer's opacity fades the glass's result, not its backdrop.
        /// The box is cut to the outermost canvas's.
        func seen(over area: Picture.Renderer.CPU.Box, _ state: Picture.Renderer.CPU.State) -> Self {
            guard let outermost = state.beneath.last else { return self }
            let area = area.intersection(outermost.box)
            let beneath = state.beneath
            let top = self
            return Self(area) { x, y in
                let (column, row) = (Int(x.rounded(.down)), Int(y.rounded(.down)))
                var pixel = outermost[column, row]
                var index = beneath.count - 2
                while index >= 0 {
                    pixel = beneath[index][column, row].composited(over: pixel)
                    index -= 1
                }
                return top[column, row].composited(over: pixel)
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// A box of raster space outside which a picture under a transform leaves its sheet transparent,
        /// or nil when no such box is known.
        package static func bounds(of picture: Picture, _ transform: Picture.Transform) -> Picture.Renderer.CPU.Box? {
            var total = Picture.Renderer.CPU.Box.empty
            for element in picture.elements {
                guard let box = bounds(of: element, transform) else { return nil }
                total = total.union(box)
            }
            return total
        }

        /// A box of raster space outside which one element under a transform draws nothing, or nil.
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
                return content.map { $0.intersection(around) } ?? around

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
        /// Draws a pane: its glass's shadows over what is behind, then over the region the glass's pixel of the
        /// picture as it stood before the shadows, read through the pane. Pixels on the boundary and under the light's
        /// line take the mean of 3 × 3 points and those in the outer two fifths of the rim, where the bend changes
        /// fast, of 2 × 2; a point outside the region keeps what was there.
        mutating func draw(_ pane: Picture.Glass.Pane, _ state: Picture.Renderer.CPU.State) {
            guard let inverse = state.inverse else { return }
            let transform = state.transform
            let determinant = abs(transform.linear.determinant)
            let scale = determinant.squareRoot()
            guard scale > 0, scale.isFinite, let rectangle = pane.region.boundingBox else { return }
            let reach = state.reach(in: box)
            let inside = Picture.Renderer.CPU.Box(rectangle, transform).expanded(1, 1).intersection(reach)
            let margin = Int((Picture.Renderer.CPU.Slab.reach(of: pane, scale: scale) * scale).rounded(.up)) + 2
            let spread = margin + Int(Swift.min(4 * Swift.max(pane.glass.frost, 0) * scale, 4096).rounded(.up))
            let before = inside.area > 0 ? seen(over: inside.expanded(spread, spread), state) : self
            let region = pane.region
            let outer = Picture.Renderer.CPU.Slab.bounds(of: pane, transform).intersection(reach)
            let coarse = Picture.Renderer.CPU.Slab.Coarse(region, over: outer, inverse, scale: scale)

            for shadow in pane.shadows where shadow.color.alpha > 0 {
                let area = outer
                let color = shadow.color.with(alpha: 1).pixel
                let strength = shadow.color.alpha
                let shift = (abs(shadow.offset[0]) + abs(shadow.offset[1])) * scale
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
            let frost = Picture.Renderer.CPU.Frost(before, over: inside.expanded(margin, margin).intersection(before.box), deviation: deviation)
            let shading = Picture.Glass.Shading(pane.glass, studio: state.studio)
            let linear = (transform[0, 0], transform[0, 1], transform[1, 0], transform[1, 1])
            let rimPixels = pane.rim * scale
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
            if let index = pane.glass.body?.index {
                let slab = Picture.Glass.Pane(
                    .ball(.init(center: .init([0, 0]), radius: .quantized(1e9))),
                    glass: pane.glass,
                    thickness: thickness,
                    rim: pane.rim,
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
                        if bound.upper < -(rimPixels + 1.5) {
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
                        let samples = depth < 1.5 ? 3 : (depth < rimPixels * 0.4 ? 2 : 1)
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
        /// Adds the sprites' light to what is behind, read at each pixel's centre, by `Picture.Sprites.composited(_:over:)`.
        mutating func draw(_ sprites: Picture.Sprites, _ state: Picture.Renderer.CPU.State) {
            guard let inverse = state.inverse else { return }
            let tiles = Picture.Renderer.CPU.Tiles(sprites, state.transform, over: state.reach(in: box))
            let map = inverse
            let profile = sprites.profile
            let box = self.box
            unsafe Picture.Renderer.CPU.Mask.reading(state.mask) { clip in
                pixels.withUnsafeMutableBufferPointer { buffer in
                    guard let base = buffer.baseAddress else { return }
                    let shared = unsafe Pixels(base: base)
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
        /// Draws a scene straight onto what is behind. Each pixel takes the mean of `samples` × `samples` points,
        /// each showing the nearest surface there over what was behind; then glass, over the picture as it stood
        /// after every other model, read at the point plus the glass's offset.
        mutating func draw(_ scene: Picture.Scene, _ state: Picture.Renderer.CPU.State) {
            let samples = Picture.Renderer.CPU.samples
            let stage = Picture.Renderer.CPU.Stage(scene, state.transform, samples: samples)
            let area = stage.bounds.intersection(state.reach(in: box))
            guard area.area > 0 else { return }
            let upper = scene.camera.projection.depth.range.upperBound
            let haze = scene.haze.map { haze in (haze: haze, pixel: haze.color.pixel, camera: scene.camera) }
            let opaque = Picture.Renderer.CPU.Stage.tiles(stage.opaque, over: area)
            let shaded = stage.lights.contains { $0 != nil }
            unsafe tiles(opaque.count) { shared, box, part in
                let (tile, numbers) = opaque[part]
                guard !numbers.isEmpty else { return }
                let weighed = shaded ? Picture.Renderer.CPU.Stage.hits(stage.opaque, numbers, in: tile, samples: samples) : []
                let hits =
                    shaded
                    ? weighed.map { Picture.Renderer.CPU.Hit.Nearest(triangle: $0.triangle, depth: $0.depth) }
                    : Picture.Renderer.CPU.Stage.nearest(stage.opaque, numbers, in: tile, samples: samples)
                unsafe Self.visit(shared, box, tile, samples) { row, column in
                    let hit = hits[row * tile.width * samples + column]
                    return hit.triangle >= 0 && hit.depth <= upper
                } value: { _, _, row, column, _, old in
                    let position = row * tile.width * samples + column
                    let hit = hits[position]
                    var color = stage.colors[hit.triangle]
                    if shaded, let light = stage.lights[hit.triangle] { color = light.pixel(weighed[position].weights, stage.ramps[light.ramp]) }
                    guard let haze else { return color.composited(over: old) }
                    let share = haze.haze.share(at: haze.camera.distance(at: hit.depth) ?? .infinity)
                    guard share > 0 else { return color.composited(over: old) }
                    return color.interpolated(to: haze.pixel, at: Float(share)).composited(over: old)
                } finish: { x, y, old, mean in
                    Picture.Renderer.CPU.limited(old, mean, state.share(x, y))
                }
            }
            guard !stage.glass.isEmpty else { return }
            let scale = abs(state.transform.linear.determinant).squareRoot()
            let frosted = Int(Swift.min(4 * (stage.surfaces.map { Swift.max($0.glass.frost, 0) }.max() ?? 0) * scale, 4096).rounded(.up))
            let reach = Swift.max(area.width, area.height) / 2 + frosted
            let before = seen(over: area.expanded(reach, reach), state)
            let around = area.expanded(Swift.max(area.width, area.height) / 2, Swift.max(area.width, area.height) / 2).intersection(before.box)
            var levels: [Double] = []
            var frosts: [Picture.Renderer.CPU.Frost] = []
            var frostOf = [Int](repeating: -1, count: scene.models.count)
            for surface in stage.surfaces where frostOf[surface.model] < 0 {
                let level = surface.glass.frost
                if let known = levels.firstIndex(of: level) {
                    frostOf[surface.model] = known
                } else if !level.isNaN {
                    frostOf[surface.model] = frosts.count
                    levels.append(level)
                    frosts.append(Picture.Renderer.CPU.Frost(before, over: around, deviation: level * scale))
                }
            }
            let glass = Picture.Renderer.CPU.Stage.tiles(stage.glass, over: area)
            let eyes = scene.models.map { scene.camera.eye(of: $0.transform) }
            let shadows = scene.shadows
            var reachOfShadows = 0.0
            var fading = 0.0
            for shadow in shadows {
                reachOfShadows = Swift.max(reachOfShadows, (abs(shadow.offset[0]) + abs(shadow.offset[1]) + 4 * Swift.max(shadow.softness, 0)) * scale)
                fading = Swift.max(fading, 4 * Swift.max(shadow.softness, 0) * scale)
            }
            let outlined =
                shadows.isEmpty
                ? nil
                : Self.silhouette(
                    stage,
                    glass: glass,
                    opaque: opaque,
                    over: area.expanded(Int(reachOfShadows) + 2, Int(reachOfShadows) + 2).intersection(state.reach(in: box)),
                    upper: upper,
                    reach: Int(Swift.min(fading, 4096).rounded(.up)) + 2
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
            let glasses = scene.models.map { model -> Picture.Glass? in
                if case .glass(let glass, _) = model.material { return glass }
                return nil
            }
            let shadings = glasses.map { Picture.Glass.Shading($0 ?? Picture.Glass(), studio: state.studio) }
            let indices = glasses.map { $0?.body.map(Picture.Renderer.CPU.Spectra.Indices.init) }
            let corners = stage.surfaces.map(\.corners)
            let models = stage.surfaces.map(\.model)
            let linear = state.transform
            let lens = Picture.Renderer.CPU.Lens(scene, state.transform)
            let measures = zip(scene.models, eyes).map { model, eye in Picture.Renderer.CPU.Body(model, eye: eye, lens: lens, scale: scale) }
            let solids = scene.models.indices.map { number -> Picture.Renderer.CPU.Solid? in
                guard glasses[number]?.body != nil else { return nil }
                return Picture.Renderer.CPU.Solid(stage.surfaces.filter { $0.model == number }, eye: eyes[number])
            }
            unsafe tiles(glass.count) { shared, box, part in
                let (tile, numbers) = glass[part]
                let covers = opaque[part].triangles
                guard !numbers.isEmpty else { return }
                let hits = Picture.Renderer.CPU.Stage.hits(stage.glass, numbers, in: tile, samples: samples)
                let nearest = Picture.Renderer.CPU.Stage.nearest(stage.opaque, covers, in: tile, samples: samples)
                func bent(_ row: Int, _ column: Int) -> (model: Int, normal: Vector<3, Double>)? {
                    let hit = hits[row * tile.width * samples + column]
                    guard hit.triangle >= 0 else { return nil }
                    let normal = corners[hit.triangle].normal(hit.weights)
                    let length = normal.length
                    guard length > 0 else { return nil }
                    return (models[hit.triangle], normal.scaled(by: 1 / length))
                }
                unsafe Self.visit(shared, box, tile, samples, thin: true) { row, column in
                    guard let first = bent(row, column) else { return false }
                    let last = samples - 1
                    for (down, across) in [(0, last), (last, 0), (last, last)] {
                        guard let other = bent(row + down, column + across), other.model == first.model,
                            other.normal.dot(first.normal) >= Picture.Renderer.CPU.Canvas.smooth
                        else { return false }
                    }
                    return true
                } taken: { row, column in
                    let position = row * tile.width * samples + column
                    let hit = hits[position]
                    let cover = nearest[position]
                    let hidden = cover.triangle >= 0 && cover.depth <= upper && cover.depth <= hit.depth
                    return hit.triangle >= 0 && hit.depth <= upper && !hidden
                } value: { x, y, row, column, centred, _ in
                    let hit = hits[row * tile.width * samples + column]
                    let model = models[hit.triangle]
                    let surface = corners[hit.triangle]
                    let normal = Picture.Scene.Camera.direction(surface.normal(hit.weights), through: eyes[model])
                    let shading = shadings[model]
                    let level = frostOf[model]
                    let frosting = Picture.Glass.frosting(facing: normal)
                    let sampleX = Double(x) + (centred ? 0.5 : (Double(column % samples) + 0.5) / Double(samples))
                    let sampleY = Double(y) + (centred ? 0.5 : (Double(row % samples) + 0.5) / Double(samples))
                    func read(_ x: Double, _ y: Double) -> Picture.Pixel {
                        level >= 0 ? frosts[level].read(x, y, frosting: frosting) : .transparent
                    }
                    if let solid = solids[model], let spectra = indices[model], let measure = measures[model] {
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
                    let offset = glasses[model]?.offset(for: normal) ?? .zero
                    let across = linear[0, 0] * offset[0] + linear[0, 1] * offset[1]
                    let down = linear[1, 0] * offset[0] + linear[1, 1] * offset[1]
                    return shading.pixel(over: read(sampleX + across, sampleY + down))
                } finish: { x, y, old, mean in
                    Picture.Renderer.CPU.limited(old, mean, state.share(x, y))
                }
            }
        }

        /// For each pixel of a tile, the mean over its `samples` × `samples` points of what `value` gives for the
        /// pixel as it is at a point that is `taken`, and of the pixel as it is at one that is not (row and column
        /// count sample points from the tile's corner), put in place by `finish`. A pixel none of whose points is
        /// taken is left alone and never read, as is one all of whose points give it back unchanged. When `thin`,
        /// a pixel all of whose points are taken takes its one point at index `samples / 2` along each side, valued as the pixel's centre, since
        /// inside a surface what changes across a pixel is smooth; a pixel on an edge keeps every point.
        static let smooth = 0.9995

        static func central(_ index: Int, _ samples: Int) -> Bool {
            index % samples == samples / 2
        }

        static func visit(
            _ pixels: Picture.Renderer.CPU.Canvas.Pixels,
            _ box: Picture.Renderer.CPU.Box,
            _ tile: Picture.Renderer.CPU.Box,
            _ samples: Int,
            thin: Bool = false,
            smooth: (_ row: Int, _ column: Int) -> Bool = { _, _ in true },
            taken: (_ row: Int, _ column: Int) -> Bool,
            value: (_ x: Int, _ y: Int, _ row: Int, _ column: Int, _ centred: Bool, _ old: Picture.Pixel) -> Picture.Pixel,
            finish: (_ x: Int, _ y: Int, _ old: Picture.Pixel, _ mean: Picture.Pixel) -> Picture.Pixel
        ) {
            var y = tile.top
            while y < tile.bottom {
                var x = tile.left
                while x < tile.right {
                    var any = false
                    var all = true
                    var point = 0
                    while point < samples * samples, !any || (thin && all) {
                        let hit = taken((y - tile.top) * samples + point / samples, (x - tile.left) * samples + point % samples)
                        any = any || hit
                        all = all && hit
                        point += 1
                    }
                    let sparse = thin && all && samples >= 2 && smooth((y - tile.top) * samples, (x - tile.left) * samples)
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
                    var row = (y - tile.top) * samples
                    while row < (y - tile.top + 1) * samples {
                        var column = (x - tile.left) * samples
                        while column < (x - tile.left + 1) * samples {
                            if sparse, !Self.central(row, samples) || !Self.central(column, samples) {
                                column += 1
                                continue
                            }
                            let sample = taken(row, column) ? value(x, y, row, column, sparse, old) : old
                            changed = changed || sample != old
                            sum += Picture.Renderer.CPU.components(sample)
                            if count == 0 { first = sample } else { uniform = uniform && sample == first }
                            count += 1
                            column += 1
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
        /// Calls `body` for each of some tiles of the canvas in order, with the canvas's pixels and box; each call
        /// writes only the pixels of its own tile.
        mutating func tiles(
            _ count: Int,
            _ body: (_ pixels: Pixels, _ box: Picture.Renderer.CPU.Box, _ part: Int) -> Void
        ) {
            let box = self.box
            pixels.withUnsafeMutableBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                let shared = unsafe Pixels(base: base)
                for part in (0..<count) { unsafe body(shared, box, part) }
            }
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// The outline of a scene's glass as drawn over a box: at the silhouette's fine points, whether the nearest
        /// glass is nearer than every opaque model there and within the far plane, and from that the signed distance.
        static func silhouette(
            _ stage: Picture.Renderer.CPU.Stage,
            glass: [(tile: Picture.Renderer.CPU.Box, triangles: [Int])],
            opaque: [(tile: Picture.Renderer.CPU.Box, triangles: [Int])],
            over box: Picture.Renderer.CPU.Box,
            upper: Double,
            reach: Int
        ) -> Picture.Renderer.CPU.Silhouette {
            let fine = Picture.Renderer.CPU.Silhouette.fine
            let columns = box.width * fine
            var inside = [Bool](repeating: false, count: columns * box.height * fine)
            var found = [[Bool]?](repeating: nil, count: glass.count)
            for part in glass.indices {
                let (tile, numbers) = glass[part]
                guard !numbers.isEmpty, tile.intersection(box).area > 0 else { continue }
                let hits = Picture.Renderer.CPU.Stage.nearest(stage.glass, numbers, in: tile, samples: fine)
                let covers = Picture.Renderer.CPU.Stage.nearest(stage.opaque, opaque[part].triangles, in: tile, samples: fine)
                let taken = zip(hits, covers).map { hit, cover in
                    let hidden = cover.triangle >= 0 && cover.depth <= upper && cover.depth <= hit.depth
                    return hit.triangle >= 0 && hit.depth <= upper && !hidden
                }
                found[part] = taken
            }
            for (part, taken) in zip(found.indices, found) {
                guard let taken else { continue }
                let tile = glass[part].tile
                let width = tile.width * fine
                for (position, value) in zip(taken.indices, taken) where value {
                    let x = (tile.left - box.left) * fine + position % width
                    let y = (tile.top - box.top) * fine + position / width
                    guard x >= 0, y >= 0, x < columns, y < box.height * fine else { continue }
                    inside[y * columns + x] = true
                }
            }
            return Picture.Renderer.CPU.Silhouette(box, inside: inside, reach: reach)
        }
    }

    extension Picture.Renderer.CPU.Canvas {
        /// Runs a plan made for this canvas's box: every command in order, on working pixels in pure Swift. `given`
        /// is the mask the plan was made within, and `beneath` the canvases beneath this one, nearest first.
        package mutating func run(
            _ plan: Picture.Renderer.Plan,
            given: Picture.Renderer.CPU.Mask? = nil,
            beneath: [Self] = []
        ) throws(Picture.Renderer.Error) {
            var canvases = [Self?](repeating: nil, count: plan.sheets.count)
            var masks = [Picture.Renderer.CPU.Mask?](repeating: nil, count: plan.clips.count)
            canvases[0] = self
            self = Self(box: .empty, pixels: [])
            defer { if let drawn = canvases[0] { self = drawn } }

            func mask(_ clipping: Picture.Renderer.Plan.Clipping) -> Picture.Renderer.CPU.Mask? {
                switch clipping {
                case .none: nil
                case .given: given
                case .clip(let clip): masks[clip]
                }
            }
            func state(_ index: Int, reading sheet: Int? = nil) -> Picture.Renderer.CPU.State {
                let state = plan.states[index]
                var under: [Self] = []
                if let sheet {
                    under = plan.beneath(sheet).compactMap { canvases[$0] } + beneath
                }
                return Picture.Renderer.CPU.State(transform: state.transform, mask: mask(state.clip), studio: state.studio, beneath: under)
            }

            for command in plan.commands {
                switch command {
                case .shape(let shape, let sheet, let index):
                    let state = state(index)
                    try canvases[sheet]?.draw(shape, state)

                case .sprites(let sprites, let sheet, let index):
                    let state = state(index)
                    canvases[sheet]?.draw(sprites, state)

                case .scene(let scene, let sheet, let index):
                    let state = state(index, reading: sheet)
                    canvases[sheet]?.draw(scene, state)

                case .pane(let pane, let sheet, let index):
                    let state = state(index, reading: sheet)
                    canvases[sheet]?.draw(pane, state)

                case .layer:
                    throw .unsupported

                case .clip(let index):
                    let clip = plan.clips[index]
                    masks[index] = try Picture.Renderer.CPU.Mask(clip, within: mask(clip.outer))

                case .unclip(let index):
                    masks[index] = nil

                case .open(let index):
                    let sheet = plan.layers[index].content
                    canvases[sheet] = Self(plan.sheets[sheet].box, repeating: .transparent)

                case .step(let step):
                    guard let inverse = Picture.Renderer.CPU.State(transform: step.transform, mask: nil).inverse else { continue }
                    let made = try Picture.Renderer.CPU.Step.steps(step.effect, step.transform, inverse)[step.ordinal]
                    if step.from == step.to {
                        if var sheet = canvases[step.to].take() {
                            made.toned(&sheet)
                            canvases[step.to] = sheet
                        }
                    } else if let sheet = canvases[step.from].take() {
                        canvases[step.to] = made.applied(to: sheet, over: plan.sheets[step.to].box)
                    }

                case .composite(let index):
                    let layer = plan.layers[index]
                    guard let sheet = canvases[layer.result].take() else { continue }
                    let mask = mask(plan.states[layer.state].clip)
                    canvases[layer.onto]?.put(sheet, of: layer.layer, over: layer.visit, within: mask)
                }
            }
        }
    }
#endif
