#if CPU
    import Picture
    import Standard_Library_Extensions

    extension Picture.Renderer.CPU {
        struct Silhouette {
            let box: Box
            let columns: Int
            let rows: Int
            let distances: [Float]
        }
    }

    extension Picture.Renderer.CPU.Silhouette {
        static let fine = 2
    }

    extension Picture.Renderer.CPU.Silhouette {
        init(_ box: Picture.Renderer.CPU.Box, inside: [Bool], reach: Int) {
            let fine = Self.fine
            let columns = box.width * fine
            let rows = box.height * fine
            let steps = reach * fine
            var found: [(within: Int, without: Int)] = []
            found.reserveCapacity(columns * rows)
            for row in (0..<rows) {
                for column in (0..<columns) {
                    found.append(Raster<Bool>.steps(row: Ordinal(UInt(row)), rows: Cardinal(UInt(rows)), reach: Cardinal(UInt(steps)), inside: { inside[$0 * columns + column] }))
                }
            }
            let scale = Float(fine)
            let distances = (0..<(columns * rows)).map { index -> Float in
                let row = index / columns
                let distance: Float = Raster<Bool>.outline(
                    column: Ordinal(UInt(index % columns)),
                    columns: Cardinal(UInt(columns)),
                    reach: Cardinal(UInt(steps)),
                    coverage: inside[index] ? .covered : .uncovered,
                    steps: { column in
                        found[row * columns + column]
                    }
                )
                return distance / scale
            }
            self.init(box: box, columns: columns, rows: rows, distances: distances)
        }

        func distance(_ x: Double, _ y: Double) -> Double {
            guard columns > 0, rows > 0, x.isFinite, y.isFinite else { return .infinity }
            let fine = Double(Self.fine)
            let across = (x - Double(box.left)) * fine - 0.5
            let down = (y - Double(box.top)) * fine - 0.5
            guard across > -2, down > -2, across < Double(columns + 1), down < Double(rows + 1) else { return .infinity }
            let distance = Raster<Float>.bilinear(
                across: Float(across),
                down: Float(down),
                value: { column, row in
                    distances[Swift.min(Swift.max(row, 0), rows - 1) * columns + Swift.min(Swift.max(column, 0), columns - 1)]
                },
                mixing: { $0.interpolated(to: $1, at: $2) }
            )
            return Double(distance)
        }
    }
#endif
