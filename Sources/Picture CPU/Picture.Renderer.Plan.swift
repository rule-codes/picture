#if CPU
    package import Picture

    extension Picture.Renderer {
        package struct Plan: Hashable, Sendable {
            package var sheets: [Sheet]

            package var states: [State]

            package var clips: [Clip] = []

            package var layers: [Layer] = []

            package var commands: [Command] = []

            package var given: Picture.Renderer.CPU.Box?

            package var whole = false
        }
    }

    extension Picture.Renderer.Plan {
        package func reach(_ state: Int, in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            switch states[state].clip {
            case .none: box
            case .given: given.map { box.intersection($0) } ?? box
            case .clip(let clip): box.intersection(clips[clip].area)
            }
        }

        package func beneath(_ sheet: Int) -> [Int] {
            var found: [Int] = []
            var next = sheets[sheet].beneath
            while let one = next {
                found.append(one)
                next = sheets[one].beneath
            }
            return found
        }
    }

    extension Picture.Renderer.Plan {
        package init(
            _ picture: Picture,
            transform: Picture.Transform,
            studio: Picture.Studio,
            over box: Picture.Renderer.CPU.Box,
            given: Picture.Renderer.CPU.Box? = nil,
            whole: Bool = false
        ) throws(Picture.Renderer.Error) {
            self.init(
                sheets: [Sheet(box: box, beneath: nil)],
                states: [State(transform: transform, clip: given == nil ? .none : .given, studio: studio)],
                given: given,
                whole: whole
            )
            try add(picture, on: 0, 0)
        }

        package init(
            opening layer: Picture.Layer,
            transform: Picture.Transform,
            studio: Picture.Studio,
            over target: Picture.Renderer.CPU.Box,
            whole: Bool = false
        ) throws(Picture.Renderer.Error) {
            self.init(sheets: [Sheet(box: target, beneath: nil)], states: [State(transform: transform, clip: .none, studio: studio)], given: nil, whole: whole)
            try open(layer, on: 0, 0, target)
        }

        mutating func add(_ picture: Picture, on sheet: Int, _ state: Int) throws(Picture.Renderer.Error) {
            for element in picture.elements {
                switch element {
                case .shape(let shape): commands.append(.shape(shape, on: sheet, state: state))
                case .sprites(let sprites): commands.append(.sprites(sprites, on: sheet, state: state))
                case .scene(let scene): commands.append(.scene(scene, on: sheet, state: state))
                case .pane(let pane): commands.append(.pane(pane, on: sheet, state: state))
                case .group(let group): try add(group, on: sheet, state)
                case .layer(let layer): try add(layer, on: sheet, state)
                }
            }
        }

        mutating func add(_ group: Picture.Group, on sheet: Int, _ state: Int) throws(Picture.Renderer.Error) {
            let outer = states[state]
            var inner = State(transform: outer.transform.multiplied(by: group.transform), clip: outer.clip, studio: group.studio ?? outer.studio)
            var clipped: Int?
            if let clip = group.clip {
                let path = clip.path.transformed(by: inner.transform)
                let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach(state, in: sheets[sheet].box))
                clips.append(Clip(path: path, rule: clip.rule, area: area, outer: outer.clip))
                clipped = clips.endIndex - 1
                inner.clip = .clip(clips.endIndex - 1)
                commands.append(.clip(clips.endIndex - 1))
            }
            states.append(inner)
            try add(group.content, on: sheet, states.endIndex - 1)
            if let clipped { commands.append(.unclip(clipped)) }
        }

        mutating func add(_ layer: Picture.Layer, on sheet: Int, _ state: Int) throws(Picture.Renderer.Error) {
            guard !Picture.Renderer.CPU.Sheet.idle(layer) else { return }
            let target = reach(state, in: sheets[sheet].box)
            guard target.area > 0 else { return }
            guard !whole else { return commands.append(.layer(layer, on: sheet, state: state)) }
            try open(layer, on: sheet, state, target)
        }

        mutating func open(_ layer: Picture.Layer, on sheet: Int, _ state: Int, _ target: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) {
            let outer = states[state]
            let transform = outer.transform
            let index = layers.count
            let first = commands.count
            states.append(State(transform: transform, clip: .none, studio: outer.studio))
            let inner = states.endIndex - 1
            let content = sheets.count
            var result = content
            if let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse {
                var steps: [Picture.Renderer.CPU.Step] = []
                var named: [(effect: Picture.Effect, ordinal: Int)] = []
                for effect in layer.effects {
                    for (ordinal, step) in try Picture.Renderer.CPU.Step.steps(effect, transform, inverse).enumerated() {
                        steps.append(step)
                        named.append((effect, ordinal))
                    }
                }
                let boxes = try Picture.Renderer.CPU.Sheet.boxes(layer, steps, transform, target)
                sheets.append(Sheet(box: boxes[0], beneath: sheet))
                layers.append(Layer(layer: layer, state: state, inner: inner, onto: sheet, content: content, result: content, target: target, visit: target, span: first..<first))
                commands.append(.open(index))
                try add(layer.content, on: content, inner)
                for (stage, (effect, ordinal)) in named.enumerated() {
                    let box = boxes[stage + 1]
                    var made = result
                    if !(steps[stage].tones && sheets[result].box == box) {
                        sheets.append(Sheet(box: box, beneath: sheet))
                        made = sheets.endIndex - 1
                    }
                    commands.append(.step(Step(layer: index, effect: effect, transform: transform, ordinal: ordinal, from: result, to: made)))
                    result = made
                }
            } else {
                sheets.append(Sheet(box: .empty, beneath: sheet))
                layers.append(Layer(layer: layer, state: state, inner: inner, onto: sheet, content: content, result: content, target: target, visit: target, span: first..<first))
                commands.append(.open(index))
            }
            commands.append(.composite(index))
            layers[index].result = result
            layers[index].visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(sheets[result].box) : target
            layers[index].span = first..<commands.count
        }
    }
#endif
