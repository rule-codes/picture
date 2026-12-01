#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// What is worked out of a layer's own sheet before it is drawn: whether it is drawn at all, its effects'
        /// steps, and the box of each stage of it, worked out backwards from the pixels its composite reads.
        package enum Sheet {}
    }

    extension Picture.Renderer.CPU.Sheet {
        /// Whether the layer's operator leaves the backdrop as it is where the sheet is transparent, so that
        /// only the sheet's own box needs visiting.
        /// Whether a layer provably changes nothing behind it, so that it is not drawn at all: an opacity of 0 under
        /// an operator that keeps the backdrop where the sheet is transparent, since the opacity scales the sheet's
        /// alpha to 0 before it is put on and such an operator then gives the backdrop exactly.
        package static func idle(_ layer: Picture.Layer) -> Bool {
            layer.opacity == 0 && keeps(layer)
        }

        package static func keeps(_ layer: Picture.Layer) -> Bool {
            guard layer.opacity.isFinite else { return false }
            switch layer.operator {
            case .sourceOver, .destination, .destinationOver, .destinationOut, .sourceAtop, .xor, .lighter: return true
            case .clear, .copy, .sourceIn, .destinationIn, .sourceOut, .destinationAtop: return false
            }
        }

        /// The steps of the layer's effects, in order, leaving out those that change nothing; nil when the
        /// layer's transform squashes the plane, so that nothing is drawn on the sheet.
        package static func steps(_ layer: Picture.Layer, _ transform: Picture.Transform) throws(Picture.Renderer.Error) -> [Picture.Renderer.CPU.Step]? {
            guard let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { return nil }
            var steps: [Picture.Renderer.CPU.Step] = []
            for effect in layer.effects {
                steps += try Picture.Renderer.CPU.Step.steps(effect, transform, inverse)
            }
            return steps
        }

        /// The box of each stage of a layer's sheet: the content's first, then each step's result, the last within
        /// the target. Each covers what the stage after it reads, cut to where that stage is known to be transparent.
        package static func boxes(
            _ layer: Picture.Layer,
            _ steps: [Picture.Renderer.CPU.Step],
            _ transform: Picture.Transform,
            _ target: Picture.Renderer.CPU.Box
        ) throws(Picture.Renderer.Error) -> [Picture.Renderer.CPU.Box] {
            var support = Picture.Renderer.CPU.Canvas.bounds(of: layer.content, transform)
            var supports = [support]
            for step in steps {
                support = step.support(support)
                supports.append(support)
            }
            var boxes = [Picture.Renderer.CPU.Box](repeating: .empty, count: supports.count)
            var needed = target
            var stage = steps.count
            while stage >= 0 {
                let box = supports[stage].map { needed.intersection($0) } ?? needed
                guard box.area <= Picture.Renderer.CPU.limit else { throw .unsupported }
                boxes[stage] = box
                if stage > 0 { needed = steps[stage - 1].reads(box) }
                stage -= 1
            }
            return boxes
        }
    }
#endif
