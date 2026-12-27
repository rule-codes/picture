#if CPU
    import Picture

    extension Picture.Renderer.CPU.Slab {
        struct Coarse {
            let box: Picture.Renderer.CPU.Box
            let columns: Int
            let distances: [Double]
        }
    }

    extension Picture.Renderer.CPU.Slab.Coarse {
        static var step: Int { 8 }
    }

    extension Picture.Renderer.CPU.Slab.Coarse {
        init(_ region: Picture.Plane.Region, over box: Picture.Renderer.CPU.Box, _ inverse: Picture.Transform, scale: Double) {
            let columns = (box.width &+ (Self.step - 1)) / Self.step + 1
            let rows = (box.height &+ (Self.step - 1)) / Self.step + 1
            var distances: [Double] = []
            distances.reserveCapacity(columns &* rows)
            for row in stride(from: 0, to: rows, by: 1) {
                for column in stride(from: 0, to: columns, by: 1) {
                    let x = Double(box.left &+ column &* Self.step) + 0.5
                    let y = Double(box.top &+ row &* Self.step) + 0.5
                    distances.append(region.distance(to: Picture.Renderer.CPU.point(inverse, x, y)) * scale)
                }
            }
            self.init(box: box, columns: columns, distances: distances)
        }

        func bound(_ x: Int, _ y: Int) -> (lower: Double, upper: Double) {
            let column = (x &- box.left &+ Self.step / 2) / Self.step
            let row = (y &- box.top &+ Self.step / 2) / Self.step
            let index = row &* columns &+ column
            guard column >= 0, row >= 0, column < columns, index >= 0, index < distances.count else { return (-.infinity, .infinity) }
            let d = distances[index]
            let slack = Double(Self.step) * 0.7072
            return (d - slack, d + slack)
        }
    }
#endif
