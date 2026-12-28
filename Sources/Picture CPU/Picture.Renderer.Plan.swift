#if CPU
    package import Picture
    import Standard_Library_Extensions

    extension Picture.Renderer {
        package struct Plan: Hashable, Sendable {
            package var sheets: [Sheet]

            package var states: [State]

            package var clips: [Clip] = []

            package var layers: [Layer] = []

            package var commands: [Command] = []

            package var given: Picture.Renderer.CPU.Box?

            package var whole: Bool
        }
    }

    extension Picture.Renderer.Plan {
        package func reach(_ state: Int, in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            reach(states.element(at: state)?.clip ?? .none, in: box)
        }

        private func reach(_ clip: Clipping, in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            switch clip {
            case .none: box
            case .given: given.map { box.intersection($0) } ?? box
            case .clip(let clip): clips.element(at: clip).map { box.intersection($0.area) } ?? box
            }
        }

        package func beneath(_ sheet: Int) -> [Int] {
            var found: [Int] = []
            var next = sheets.element(at: sheet)?.beneath
            while let one = next {
                found.append(one)
                next = sheets.element(at: one)?.beneath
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
            let state = State(transform: transform, clip: given == nil ? .none : .given, studio: studio)
            self.init(sheets: [Sheet(box: box, beneath: nil)], states: [state], given: given, whole: whole)
            try add(picture, on: (0, box), (0, state))
        }

        package init(
            opening layer: Picture.Layer,
            transform: Picture.Transform,
            studio: Picture.Studio,
            over target: Picture.Renderer.CPU.Box,
            whole: Bool = false
        ) throws(Picture.Renderer.Error) {
            let state = State(transform: transform, clip: .none, studio: studio)
            self.init(sheets: [Sheet(box: target, beneath: nil)], states: [state], given: nil, whole: whole)
            try open(layer, on: 0, (0, state), target)
        }

        private typealias Ground = (index: Int, box: Picture.Renderer.CPU.Box)

        private typealias Under = (index: Int, state: State)

        private mutating func add(_ picture: Picture, on sheet: Ground, _ under: Under) throws(Picture.Renderer.Error) {
            for element in picture.elements {
                switch element {
                case .shape(let shape): commands.append(.shape(shape, on: sheet.index, state: under.index))
                case .sprites(let sprites): commands.append(.sprites(sprites, on: sheet.index, state: under.index))
                case .scene(let scene): commands.append(.scene(scene, on: sheet.index, state: under.index))
                case .pane(let pane): commands.append(.pane(pane, on: sheet.index, state: under.index))
                case .group(let group): try add(group, on: sheet, under.state)
                case .layer(let layer): try add(layer, on: sheet, under)
                }
            }
        }

        private mutating func add(_ group: Picture.Group, on sheet: Ground, _ outer: State) throws(Picture.Renderer.Error) {
            var inner = State(transform: outer.transform.multiplied(by: group.transform), clip: outer.clip, studio: group.studio ?? outer.studio)
            var clipped: Int?
            if let clip = group.clip {
                let path = clip.path.transformed(by: inner.transform)
                let area = Picture.Renderer.CPU.Canvas.bounds(of: path).intersection(reach(outer.clip, in: sheet.box))
                let index = clips.count
                clips.append(Clip(path: path, rule: clip.rule, area: area, outer: outer.clip))
                clipped = index
                inner.clip = .clip(index)
                commands.append(.clip(index))
            }
            let index = states.count
            states.append(inner)
            try add(group.content, on: sheet, (index, inner))
            if let clipped { commands.append(.unclip(clipped)) }
        }

        private mutating func add(_ layer: Picture.Layer, on sheet: Ground, _ under: Under) throws(Picture.Renderer.Error) {
            guard !Picture.Renderer.CPU.Sheet.idle(layer) else { return }
            let target = reach(under.state.clip, in: sheet.box)
            guard target.area > 0 else { return }
            guard !whole else { return commands.append(.layer(layer, on: sheet.index, state: under.index)) }
            try open(layer, on: sheet.index, under, target)
        }

        private mutating func open(_ layer: Picture.Layer, on sheet: Int, _ outer: Under, _ target: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) {
            let transform = outer.state.transform
            let index = layers.count
            let first = commands.count
            let inner: Under = (states.count, State(transform: transform, clip: .none, studio: outer.state.studio))
            states.append(inner.state)
            var steps: [Picture.Renderer.CPU.Step] = []
            var named: [(effect: Picture.Effect, ordinal: Int, tones: Bool)] = []
            var boxes: [Picture.Renderer.CPU.Box] = []
            if let inverse = Picture.Renderer.CPU.State(transform: transform, mask: nil).inverse {
                for effect in layer.effects {
                    for (ordinal, step) in try Picture.Renderer.CPU.Step.steps(effect, transform, inverse).enumerated() {
                        steps.append(step)
                        named.append((effect, ordinal, step.tones))
                    }
                }
                boxes = try Picture.Renderer.CPU.Sheet.boxes(layer, steps, transform, target)
            }
            let content: Ground = (sheets.count, boxes.first ?? .empty)
            sheets.append(Sheet(box: content.box, beneath: sheet))
            layers.append(
                Layer(
                    layer: layer,
                    state: outer.index,
                    inner: inner.index,
                    onto: sheet,
                    content: content.index,
                    result: content.index,
                    target: target,
                    visit: target,
                    span: first..<first
                )
            )
            commands.append(.open(index))
            if !boxes.isEmpty { try add(layer.content, on: content, inner) }
            var result = content
            for ((effect, ordinal, tones), box) in zip(named, boxes.dropFirst()) {
                var made = result
                if !(tones && result.box == box) {
                    made = (sheets.count, box)
                    sheets.append(Sheet(box: box, beneath: sheet))
                }
                commands.append(.step(Step(layer: index, effect: effect, transform: transform, ordinal: ordinal, from: result.index, to: made.index)))
                result = made
            }
            commands.append(.composite(index))
            if (0..<layers.count).contains(index) {
                layers[index].result = result.index
                layers[index].visit = Picture.Renderer.CPU.Sheet.keeps(layer) ? target.intersection(result.box) : target
                layers[index].span = commands.indices.dropFirst(first)
            }
        }
    }
#endif
