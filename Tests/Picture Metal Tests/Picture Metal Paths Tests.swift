import Testing

#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    @testable import Picture_Metal

    extension `Metal Tests` {
        @Test
        func `A blur spread straight over its box holds the pixels of one spread over the padded box and cut to it`() throws {
            guard var context = Picture.Renderer.Metal.Context() else { return }
            try context.drawing(
                { (drawing: inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) in
                    let source = Picture.Renderer.CPU.Box(left: -3, top: 2, right: 41, bottom: 37)
                    let pixels = (0..<source.area).map { index in
                        let x = Float(index % 13) / 13
                        let y = Float(index % 7) / 7
                        return Picture.Color(red: x, green: y, blue: 1 - x, alpha: 0.3 + 0.7 * y).pixel
                    }
                    let sheet = try drawing.canvas(Picture.Renderer.CPU.Canvas(box: source, pixels: pixels))
                    for deviations in [(0.7, 2.5), (3.0, 0.0), (0.0, 1.5), (4.5, 4.5)] {
                        guard
                            let across = Picture.Renderer.CPU.Spread(deviation: deviations.0),
                            let down = Picture.Renderer.CPU.Spread(deviation: deviations.1)
                        else { continue }
                        let box = Picture.Renderer.CPU.Box(left: 2, top: 5, right: 33, bottom: 30)
                        let fast = try drawing.blurred(across, down, sheet, over: box)
                        let padded = box.expanded(across.reach, down.reach)
                        let spread = try drawing.spread(down, try drawing.spread(across, sheet, over: padded, down: false), over: padded, down: true)
                        let plain = try drawing.copied(box, from: spread)
                        try drawing.flush()
                        #expect(fast.box == box)
                        #expect(fast.pixels == plain.pixels, "\(deviations)")
                    }
                },
                done: { _, _ in }
            )
        }

        @Test
        func `The edges of rings under a transform are those of the rings mapped and joined one corner to the next`() {
            let rings: Picture.Renderer.Metal.Outlines.Rings = [
                [(x: 1.5, y: 2.25), (x: 30.1, y: 4.0), (x: 18.7, y: 33.3), (x: 2.0, y: 20.5)],
                [(x: 10, y: 10)],
                [(x: 5, y: 5), (x: 25, y: 5)],
                [(x: -4.5, y: 12.5), (x: 44.25, y: 12.5), (x: 20, y: 39.9)],
            ]
            let area = Picture.Renderer.CPU.Box(left: -2, top: 1, right: 42, bottom: 40)
            for transform in [nil, Picture.Transform(rows: [[0.8, 0.5, 6], [-0.4, 1.1, 4]])] {
                var plain: [SIMD4<Float>] = []
                for ring in rings {
                    let points =
                        transform.map { t in
                            ring.map { (x: t[0, 0] * $0.x + t[0, 1] * $0.y + t[0, 2], y: t[1, 0] * $0.x + t[1, 1] * $0.y + t[1, 2]) }
                        } ?? ring
                    guard points.count > 1 else { continue }
                    for (start, end) in zip(points, points.dropFirst() + points.prefix(1)) {
                        Picture.Renderer.Edges.add(start, end, in: area, to: &plain)
                    }
                }
                let edges = Picture.Renderer.Edges(rings, under: transform, evenOdd: false, in: area)
                #expect(edges.ends == plain)
            }
        }
    }
#endif
