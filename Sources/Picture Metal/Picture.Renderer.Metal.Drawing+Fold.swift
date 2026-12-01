#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// What a layer's composite does itself in place of passes over the layer's sheet: the mask the layer's
        /// content ends on and the grains its effects end on, all of them or none, with the layer whose sheet is still drawn.
        struct Fold {
            /// The layer without what is folded: its sheet is drawn, and kept, as any layer's.
            var inner: Picture.Layer

            /// The image a mask the content ends on puts on with destination-in, or nil.
            var veil: Picture.Shape?

            /// The grains the effects end on, in order.
            var grains: [Picture.Effect.Grain]
        }

        /// The most grains a composite applies itself.
        ///
        /// `Child` holds as many.
        static let grains = 4

        /// Whether an effect under a transform leaves a sheet as it is: a blur whose spreads read only each
        /// pixel's own, as a blur far narrower than a pixel does.
        static func still(_ effect: Picture.Effect, _ transform: Picture.Transform, _ inverse: Picture.Transform) throws(Picture.Renderer.Error) -> Bool {
            guard case .blur = effect else { return false }
            for step in try Picture.Renderer.CPU.Step.steps(effect, transform, inverse) {
                guard case .blur(let across, let down) = step, across.still, down.still else { return false }
            }
            return true
        }

        /// What of a layer under a transform its composite does itself, or nil when that is nothing. Grains are
        /// taken from the end of the effects. A mask is taken when the content ends on a layer that puts one image
        /// on with destination-in and every effect before the grains leaves the sheet as it is, so that putting
        /// the mask on after them gives the same pixels; those effects are then left out.
        static func fold(_ layer: Picture.Layer, under transform: Picture.Transform) throws(Picture.Renderer.Error) -> Fold? {
            guard let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { return nil }
            var effects = layer.effects
            var grains: [Picture.Effect.Grain] = []
            while case .grain(let grain)? = effects.last {
                if try !Picture.Renderer.CPU.Step.steps(.grain(grain), transform, inverse).isEmpty { grains.insert(grain, at: 0) }
                effects.removeLast()
            }
            if grains.count > Self.grains {
                grains = []
                effects = layer.effects
            }
            var veil: Picture.Shape?
            if case .layer(let mask)? = layer.content.elements.last, mask.operator == .destinationIn, mask.blend == .normal, mask.opacity == 1,
                mask.effects.isEmpty, mask.content.elements.count == 1, case .shape(let shape) = mask.content.elements[0], shape.stroke == nil,
                let fill = shape.fill, case .image(let image) = fill.paint, Picture.Renderer.Metal.Fallback(.shape(shape)) == nil,
                Picture.Renderer.Metal.Images.part(image) != nil, Picture.Renderer.Metal.Images.back(image, inverse) != nil
            {
                var stills = true
                for effect in effects where stills { stills = try still(effect, transform, inverse) }
                if stills {
                    veil = shape
                    effects = []
                }
            }
            guard veil != nil || !grains.isEmpty else { return nil }
            let content = veil == nil ? layer.content : Picture(Array(layer.content.elements.dropLast()))
            return Fold(inner: Picture.Layer(content, effects: effects), veil: veil, grains: grains)
        }

        /// A sheet as the kernels that fold read it, with the buffers of its mask: the image's sheet and the share
        /// of each pixel of `area` the image's shape covers. The coverage is given up by the caller.
        mutating func child(
            _ sheet: Picture.Renderer.Metal.Canvas,
            of layer: Picture.Layer,
            _ fold: Fold,
            _ state: State,
            over visit: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> (child: Child, veil: any MTLBuffer, coverage: any MTLBuffer) {
            let transform = state.cpu.transform
            var child = Child()
            child.box = sheet.corners
            child.mode = SIMD4(Picture.Renderer.index(layer.operator), Picture.Renderer.index(layer.blend), 0, 0)
            child.opacity = SIMD4(layer.opacity, 0, 0, 0)
            child.counts = SIMD4(fold.veil == nil ? 0 : 1, Int32(fold.grains.count), 0, 0)
            try child.grain(fold.grains, under: transform)
            var veil = empty
            var coverage = empty
            if let shape = fold.veil, let fill = shape.fill, case .image(let image) = fill.paint {
                let inner = Picture.Renderer.CPU.State(transform: transform, mask: nil, studio: state.cpu.studio)
                guard let (part, source) = Picture.Renderer.Metal.Images.part(image), let inverse = inner.inverse,
                    let back = Picture.Renderer.Metal.Images.back(image, inverse)
                else { throw .unsupported }
                if let covered = try self.covered(shape, inner, visit.intersection(sheet.box)).first {
                    switch covered.coverage {
                    case .computed(let shares):
                        report(.outline)
                        coverage = try buffer(shares)
                        child.coverBox = Picture.Renderer.Metal.Canvas.corners(covered.area)

                    case .edges(let edges):
                        if !edges.ends.isEmpty {
                            coverage = try self.coverage(edges, over: covered.area)
                            child.coverBox = Picture.Renderer.Metal.Canvas.corners(covered.area)
                        }
                    }
                }
                let image = try self.sheet(of: part, source, under: state.cpu.studio)
                veil = image.buffer
                child.maskBox = image.corners
                child.maskAcross = SIMD4(Float(back[0, 0]), Float(back[0, 1]), Float(back[0, 2]), 0)
                child.maskDown = SIMD4(Float(back[1, 0]), Float(back[1, 1]), Float(back[1, 2]), 0)
            }
            return (child, veil, coverage)
        }

        /// Puts a layer down with its last mask and grains applied by the composite itself, pixel for pixel as the
        /// passes over its sheet would leave it; false for a layer with neither.
        mutating func folded(
            _ layer: Picture.Layer,
            on canvas: Picture.Renderer.Metal.Canvas,
            _ state: State,
            _ target: Picture.Renderer.CPU.Box,
            beneath: [Picture.Renderer.Metal.Canvas]
        ) throws(Picture.Renderer.Error) -> Bool {
            guard let fold = try Self.fold(layer, under: state.cpu.transform) else { return false }
            let (sheet, _, kept) = try self.sheet(of: fold.inner, state, target, beneath: [canvas] + beneath, deferring: false)
            let visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(sheet.box) : target
            guard visit.area > 0 else {
                if !kept { retire(sheet.buffer) }
                return true
            }
            var (child, veil, coverage) = try self.child(sheet, of: layer, fold, state, over: visit)
            var canvasBox = canvas.corners
            var visitBox = Picture.Renderer.Metal.Canvas.corners(visit)
            var maskBox = state.mask.map { Picture.Renderer.Metal.Canvas.corners($0.box) } ?? .zero
            var masks = Int32(state.mask == nil ? 0 : 1)
            try Self.dispatch(encoding(), held == nil, gpu.folding, visit.width, visit.height) { encoder in
                encoder.setBuffer(canvas.buffer, offset: 0, index: 0)
                unsafe encoder.setBytes(&canvasBox, length: 16, index: 1)
                unsafe encoder.setBytes(&visitBox, length: 16, index: 2)
                encoder.setBuffer(sheet.buffer, offset: 0, index: 3)
                encoder.setBuffer(veil, offset: 0, index: 4)
                encoder.setBuffer(coverage, offset: 0, index: 5)
                encoder.setBuffer(state.mask?.buffer ?? empty, offset: 0, index: 6)
                unsafe encoder.setBytes(&maskBox, length: 16, index: 7)
                unsafe encoder.setBytes(&child, length: MemoryLayout<Child>.stride, index: 8)
                unsafe encoder.setBytes(&masks, length: 4, index: 9)
            }
            if coverage !== empty { retire(coverage) }
            if !kept { retire(sheet.buffer) }
            return true
        }
    }
#endif
