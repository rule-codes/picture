#if WebGPU
    import Picture
    import Picture_CPU
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Context {
        /// Runs a plan made for a canvas's box: every command in order, as commands for the GPU. A plan that holds
        /// sprites, a scene or a pane, which only the renderer in pure Swift draws yet, is refused.
        /// The canvas's pixels end on the heap, or stay in its texture where `settled` is false.
        mutating func run(
            _ plan: Picture.Renderer.Plan,
            on canvas: Picture.Renderer.WebGPU.Canvas,
            _ covered: [(command: Int, covered: Picture.Renderer.WebGPU.Covered)],
            _ spots: [Picture.Renderer.WebGPU.Atlas.Spot?],
            settled: Bool = true
        ) throws(Picture.Renderer.Error) {
            var canvases = [Picture.Renderer.WebGPU.Canvas?](repeating: nil, count: plan.sheets.count)
            var masks = [(cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)?](repeating: nil, count: plan.clips.count)
            canvases[0] = canvas

            func mask(_ clipping: Picture.Renderer.Plan.Clipping) -> (cpu: Picture.Renderer.CPU.Mask, gpu: Picture.Renderer.WebGPU.Mask)? {
                guard case .clip(let clip) = clipping else { return nil }
                return masks[clip]
            }
            func state(_ index: Int) -> Picture.Renderer.WebGPU.State {
                let state = plan.states[index]
                return .init(cpu: Picture.Renderer.CPU.State(transform: state.transform, mask: nil, studio: state.studio), mask: mask(state.clip)?.gpu)
            }

            var next = 0
            var place = 0
            while place < plan.commands.count {
                let command = plan.commands[place]
                place += 1
                switch command {
                case .shape(_, let sheet, let index):
                    while next < covered.count, covered[next].command == place - 1 {
                        let one = next
                        next += 1
                        guard let canvas = canvases[sheet], let spot = spots[one] else { continue }
                        try draw(covered[one].covered, spot, on: canvas, state(index))
                    }
                case .sprites, .scene, .pane, .layer:
                    throw .unsupported

                case .clip(let index):
                    let clip = plan.clips[index]
                    let made = try Picture.Renderer.CPU.Mask(clip, within: mask(clip.outer)?.cpu)
                    masks[index] = (made, Picture.Renderer.WebGPU.Mask(box: made.box, place: try take(made.values)))

                case .unclip(let index):
                    masks[index] = nil

                case .open(let index):
                    let sheet = plan.layers[index].content
                    canvases[sheet] = try blank(plan.sheets[sheet].box)

                case .step(let step):
                    guard let sheet = canvases[step.from] else { continue }
                    let box = plan.sheets[step.to].box
                    // WHY: Grains one after another over one box run in one kernel, four to a run.
                    var grains: [Picture.Effect.Grain] = []
                    var last = step
                    if case .grain(let grain) = step.effect {
                        grains.append(grain)
                        while place < plan.commands.count, case .step(let following) = plan.commands[place], following.layer == step.layer,
                            case .grain(let grain) = following.effect, plan.sheets[following.to].box == box
                        {
                            grains.append(grain)
                            last = following
                            place += 1
                        }
                    }
                    let made: Picture.Renderer.WebGPU.Canvas
                    if grains.isEmpty {
                        guard let inverse = Picture.Renderer.CPU.State(transform: step.transform, mask: nil).inverse else { continue }
                        let cpu = try Picture.Renderer.CPU.Step.steps(step.effect, step.transform, inverse)[step.ordinal]
                        made = try applied(cpu, step.effect, to: sheet, over: box, under: step.transform)
                    } else {
                        made = try grained(grains, sheet, over: box, under: step.transform)
                    }
                    if made.place != sheet.place { retire(sheet.place) }
                    canvases[step.from] = nil
                    canvases[last.to] = made

                case .composite(let index):
                    let layer = plan.layers[index]
                    guard let sheet = canvases[layer.result], let canvas = canvases[layer.onto] else { continue }
                    canvases[layer.result] = nil
                    let mask = mask(plan.states[layer.state].clip)?.gpu
                    // WHY: These four the GPU's blending does, so neither sheet goes to the heap. Multiply is two
                    // draws: the layer times the pixel with the pixel kept where the layer is clear, then the layer
                    // added where the pixel was clear.
                    let blends: (kind: Int32, [Shader.WebGPU.Blend])?
                    switch (Picture.Renderer.index(layer.layer.operator), Picture.Renderer.index(layer.layer.blend)) {
                    case (3, 0): blends = (0, [.over])
                    case (3, 1): blends = (0, [.init(source: .target, target: .sourceAlphaLeft), .init(source: .targetAlphaLeft, target: .one)])
                    case (6, 0): blends = (1, [.init(source: .zero, target: .sourceAlphaLeft)])
                    case (8, 0): blends = (2, [.init(source: .zero, target: .sourceAlphaLeft)])
                    default: blends = nil
                    }
                    if let blends, let within = Self.within(layer.visit, of: canvas) {
                        let texture = try texture(of: sheet)
                        var bound = Picture.Renderer.WebGPU.Bound()
                        bound.place(empty)
                        bound.value(canvas.box.corners)
                        bound.value(layer.visit.corners)
                        bound.place(empty)
                        bound.value(sheet.box.corners)
                        bound.place(mask?.place ?? empty)
                        bound.value(mask?.box.corners ?? .zero)
                        bound.value(SIMD4<Int32>(blends.kind, 0, mask == nil ? 0 : 1, 0))
                        bound.value(layer.layer.opacity)
                        for blend in blends.1 {
                            try draw(.init(vertex: "whole", fragment: "layered", blend: blend), vertices: 3, bound, textures: [texture], within: within, on: canvas)
                        }
                    } else if layer.visit.area > 0 {
                        try settle(sheet)
                        try settle(canvas)
                        var bound = Picture.Renderer.WebGPU.Bound()
                        bound.place(canvas.place)
                        bound.value(canvas.box.corners)
                        bound.value(layer.visit.corners)
                        bound.place(sheet.place)
                        bound.value(sheet.box.corners)
                        bound.place(mask?.place ?? empty)
                        bound.value(mask?.box.corners ?? .zero)
                        bound.value(SIMD4<Int32>(Picture.Renderer.index(layer.layer.operator), Picture.Renderer.index(layer.layer.blend), mask == nil ? 0 : 1, 0))
                        bound.value(layer.layer.opacity)
                        try dispatch("composite", layer.visit.width, layer.visit.height, bound)
                    }
                    retire(sheet.place)
                }
            }
            if settled { try settle(canvas) } else { emit(canvas.place) }
        }
    }
#endif
