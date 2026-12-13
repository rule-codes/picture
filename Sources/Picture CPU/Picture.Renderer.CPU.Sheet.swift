#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        package enum Sheet {}
    }

    extension Picture.Renderer.CPU.Sheet {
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

        package static func steps(_ layer: Picture.Layer, _ transform: Picture.Transform) throws(Picture.Renderer.Error) -> [Picture.Renderer.CPU.Step]? {
            guard let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse else { return nil }
            var steps: [Picture.Renderer.CPU.Step] = []
            for effect in layer.effects {
                steps += try Picture.Renderer.CPU.Step.steps(effect, transform, inverse)
            }
            return steps
        }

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
