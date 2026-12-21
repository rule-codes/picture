#if ISO_18004
    public import ISO_18004
    public import Picture

    extension ISO.`18004`.Symbol {
        public var marks: [(column: Int, row: Int)] {
            [(0, 0), (size - 7, 0), (0, size - 7)]
        }

        public func dots(
            at corner: Picture.Plane.Point<2>,
            side: Double,
            ink: Picture.Color,
            bare: (_ column: Int, _ row: Int) -> Bool = { _, _ in false }
        ) -> [Picture.Element] {
            let module = side / Double(size)
            let (left, top) = (corner[0], corner[1])
            let marks = marks
            var elements: [Picture.Element] = []
            for mark in marks {
                let (x, y) = (left + Double(mark.column) * module, top + Double(mark.row) * module)
                let blocks: [(dx: Double, dy: Double, width: Double, height: Double, radius: Double)] = [
                    (0, 0, 7, 1, 0.45), (0, 6, 7, 1, 0.45), (0, 0, 1, 7, 0.45), (6, 0, 1, 7, 0.45), (2, 2, 3, 3, 0.9),
                ]
                for block in blocks {
                    let box = Picture.Plane.Rectangle(
                        x: .quantized(x + block.dx * module),
                        y: .quantized(y + block.dy * module),
                        width: .quantized(block.width * module),
                        height: .quantized(block.height * module)
                    )
                    elements.append(.fill(Picture.Plane.Path(box, radius: .quantized(block.radius * module)), .solid(ink)))
                }
            }
            var marked: Set<Int> = []
            for mark in marks {
                for row in mark.row..<(mark.row + 7) {
                    for column in mark.column..<(mark.column + 7) { marked.insert(row * size + column) }
                }
            }
            for row in 0..<size {
                for column in 0..<size where modules[row][column] && !bare(column, row) {
                    guard !marked.contains(row * size + column) else { continue }
                    let centre = Picture.Plane.Point<2>([left + (Double(column) + 0.5) * module, top + (Double(row) + 0.5) * module])
                    elements.append(.fill(Picture.Plane.Path.circle(center: centre, radius: 0.47 * module), .solid(ink)))
                }
            }
            return elements
        }
    }
#endif
