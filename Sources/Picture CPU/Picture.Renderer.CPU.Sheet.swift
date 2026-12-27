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
            var stages: [(step: Picture.Renderer.CPU.Step, support: Picture.Renderer.CPU.Box?)] = []
            stages.reserveCapacity(steps.count)
            for step in steps {
                stages.append((step, support))
                support = step.support(support)
            }
            var box = try held(target, by: support)
            var boxes = [box]
            for stage in stages.reversed() {
                box = try held(stage.step.reads(box), by: stage.support)
                boxes.append(box)
            }
            boxes.reverse()
            return boxes
        }

        static func held(
            _ needed: Picture.Renderer.CPU.Box,
            by support: Picture.Renderer.CPU.Box?
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.CPU.Box {
            let box = support.map { needed.intersection($0) } ?? needed
            guard box.area <= Picture.Renderer.CPU.limit else { throw .unsupported }
            return box
        }
    }
#endif
