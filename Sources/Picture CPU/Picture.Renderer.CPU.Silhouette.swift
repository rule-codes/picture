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
        static var fine: Int { 2 }
    }

    extension Picture.Renderer.CPU.Silhouette {
        init(_ box: Picture.Renderer.CPU.Box, inside: [Bool], reach: Int32) {
            let columns = box.width &* Self.fine
            let rows = box.height &* Self.fine
            let steps = Cardinal((Int(reach) &* Self.fine).magnitude)
            var found: [(within: Int, without: Int)] = []
            found.reserveCapacity(inside.count)
            for row in stride(from: 0, to: rows, by: 1) {
                for column in stride(from: 0, to: columns, by: 1) {
                    found.append(Raster<Bool>.steps(row: Ordinal(row.magnitude), rows: Cardinal(rows.magnitude), reach: steps, inside: { inside.element(at: $0 &* columns &+ column) ?? false }))
                }
            }
            let scale = Float(Self.fine)
            var distances: [Float] = []
            distances.reserveCapacity(inside.count)
            for row in stride(from: 0, to: rows, by: 1) {
                for column in stride(from: 0, to: columns, by: 1) {
                    let distance: Float = Raster<Bool>.outline(
                        column: Ordinal(column.magnitude),
                        columns: Cardinal(columns.magnitude),
                        reach: steps,
                        coverage: inside.element(at: row &* columns &+ column) == true ? .covered : .uncovered,
                        steps: { found[row &* columns &+ Swift.min(Swift.max($0, 0), columns &- 1)] }
                    )
                    distances.append(distance / scale)
                }
            }
            self.init(box: box, columns: columns, rows: rows, distances: distances)
        }

        func distance(_ x: Double, _ y: Double) -> Double {
            guard columns > 0, rows > 0, x.isFinite, y.isFinite else { return .infinity }
            let fine = Double(Self.fine)
            let across = (x - Double(box.left)) * fine - 0.5
            let down = (y - Double(box.top)) * fine - 0.5
            guard across > -2, down > -2, across < Double(columns) + 1, down < Double(rows) + 1 else { return .infinity }
            let distance = Raster<Float>.bilinear(
                across: Float(across),
                down: Float(down),
                value: { column, row in
                    distances[Swift.min(Swift.max(row, 0), rows &- 1) &* columns &+ Swift.min(Swift.max(column, 0), columns &- 1)]
                },
                mixing: { $0.interpolated(to: $1, at: $2) }
            )
            return Double(distance)
        }
    }
#endif
