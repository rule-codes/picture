#if CPU
    package import Picture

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
