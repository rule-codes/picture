#if ISO_18004
    public import ISO_18004
    public import Picture

    extension ISO.`18004`.Symbol {
        /// Where the three corner marks begin, as a column and a row: each is seven modules across.
        public var marks: [(column: Int, row: Int)] {
            [(0, 0), (size - 7, 0), (0, size - 7)]
        }

        /// The symbol in ink on a square `side` across, its top left at `corner`: a dot for each dark module,
        /// and each corner mark as a frame around a block. A module for which `bare` holds is left out, as
        /// under a mark laid over the symbol; the symbol's own correction has to carry what is left out. The
        /// quiet zone around the symbol is not drawn and is the caller's to keep clear.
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
            for row in 0..<size {
                for column in 0..<size where modules[row][column] && !bare(column, row) {
                    guard !marks.contains(where: { column >= $0.column && column < $0.column + 7 && row >= $0.row && row < $0.row + 7 }) else { continue }
                    let centre = Picture.Plane.Point<2>([left + (Double(column) + 0.5) * module, top + (Double(row) + 0.5) * module])
                    elements.append(.fill(Picture.Plane.Path(Picture.Plane.Circle(center: centre, radius: .quantized(0.47 * module))), .solid(ink)))
                }
            }
            return elements
        }
    }
#endif
