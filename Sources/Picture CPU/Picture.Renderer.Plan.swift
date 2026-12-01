#if CPU
    package import Picture

    extension Picture.Renderer {
        /// What drawing a picture over a box of raster space comes to, worked out once for every renderer: the sheets
        /// it draws on with their boxes, the clips, the layers, and the commands in the order they run. A renderer
        /// runs the commands and decides nothing about layers, sheets or effects itself.
        ///
        /// The plan is a value of data alone: it holds no pixels and no functions, so two plans are compared, and a
        /// renderer knows every sheet's box before it draws the first.
        package struct Plan: Hashable, Sendable {
            /// The sheets drawn on. The first is the canvas the picture is drawn over.
            package var sheets: [Sheet]

            /// Where elements draw. The first is where the picture itself draws.
            package var states: [State]

            /// The clips of the picture's groups.
            package var clips: [Clip] = []

            /// The picture's layers that are drawn.
            package var layers: [Layer] = []

            /// What is done, in order.
            package var commands: [Command] = []

            /// The box of the mask the canvas was given with the picture, if it was given one.
            package var given: Picture.Renderer.CPU.Box?

            /// Whether layers are left whole, each as one `layer` command, for a renderer that plans a layer's
            /// content only once it opens the layer, as one that keeps layers' sheets from picture to picture does.
            package var whole = false
        }
    }

    extension Picture.Renderer.Plan {
        /// The pixels of a box that an element drawing in a state may change.
        package func reach(_ state: Int, in box: Picture.Renderer.CPU.Box) -> Picture.Renderer.CPU.Box {
            switch states[state].clip {
            case .none: box
            case .given: given.map { box.intersection($0) } ?? box
            case .clip(let clip): box.intersection(clips[clip].area)
            }
        }

        /// The sheets beneath a sheet, nearest first: for each layer the sheet stands in, the sheet that layer goes
        /// onto.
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
#endif
