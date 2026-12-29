#if CPU
    import Picture

    extension Picture.Renderer.CPU.Slab {
        struct Coarse {
            let box: Picture.Renderer.CPU.Box
            let columns: Int
            let distances: [Double]
            let slack: Double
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
            self.init(box: box, columns: columns, distances: distances, slack: Double(Self.step) * 0.7072 * Swift.max(Self.stretch(inverse) * scale, 1))
        }

        static func stretch(_ transform: Picture.Transform) -> Double {
            let (a, b, c, d) = (transform[0, 0], transform[0, 1], transform[1, 0], transform[1, 1])
            let sum = a * a + b * b + c * c + d * d
            let turned = (a * a + b * b - c * c - d * d, 2 * (a * c + b * d))
            return ((sum + (turned.0 * turned.0 + turned.1 * turned.1).squareRoot()) / 2).squareRoot()
        }

        func bound(_ x: Int, _ y: Int) -> (lower: Double, upper: Double) {
            let column = (x &- box.left &+ Self.step / 2) / Self.step
            let row = (y &- box.top &+ Self.step / 2) / Self.step
            let index = row &* columns &+ column
            guard column >= 0, row >= 0, column < columns, index >= 0, index < distances.count else { return (-.infinity, .infinity) }
            let d = distances[index]
            return (d - slack, d + slack)
        }
    }
#endif
