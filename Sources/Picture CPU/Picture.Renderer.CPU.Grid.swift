#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Grid<Element> {
            let box: Box
            private(set) var lists: [[Element]]

            init(_ box: Box) {
                self.box = box
                let count = Self.whole(box.width) &* Self.whole(box.height)
                var lists: [[Element]] = []
                lists.reserveCapacity(count)
                for _ in stride(from: 0, to: count, by: 1) { lists.append([]) }
                self.lists = lists
            }
        }
    }

    extension Picture.Renderer.CPU.Grid {
        static var side: Int { 32 }

        static func whole(_ length: Int) -> Int { (length &+ (side - 1)) / side }

        var columns: Int { Self.whole(box.width) }

        mutating func add(_ element: Element, over reach: Picture.Renderer.CPU.Box, unless misses: (_ around: Picture.Renderer.CPU.Box) -> Bool = { _ in false }) {
            let reach = reach.expanded(1, 1).intersection(box)
            guard reach.area > 0 else { return }
            let columns = columns
            let across = (left: (reach.left - box.left) / Self.side, right: (reach.right - 1 - box.left) / Self.side)
            let down = (top: (reach.top - box.top) / Self.side, bottom: (reach.bottom - 1 - box.top) / Self.side)
            for row in stride(from: down.top, through: down.bottom, by: 1) {
                for column in stride(from: across.left, through: across.right, by: 1) where !misses(square(column, row).expanded(1, 1)) {
                    let place = row &* columns &+ column
                    if place >= 0, place < lists.count { lists[place].append(element) }
                }
            }
        }

        func square(_ column: Int, _ row: Int) -> Picture.Renderer.CPU.Box {
            let left = box.left &+ column &* Self.side
            let top = box.top &+ row &* Self.side
            return Picture.Renderer.CPU.Box(left: left, top: top, right: left &+ Self.side, bottom: top &+ Self.side)
        }

        func tile(_ position: Int) -> Picture.Renderer.CPU.Box {
            guard columns > 0 else { return .empty }
            return square(position % columns, position / columns).intersection(box)
        }
    }
#endif
