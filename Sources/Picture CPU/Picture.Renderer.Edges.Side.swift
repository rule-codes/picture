#if CPU
    import Picture

    extension Picture.Renderer.Edges {
        struct Side {
            let start: End
            let end: End
            let length: Double
            let normal: (x: Double, y: Double)
        }
    }

    extension Picture.Renderer.Edges.Side {
        typealias End = (vertex: Int, point: (x: Double, y: Double))
    }

    extension Picture.Renderer.Edges.Side {
        init(from start: End, to end: End, half: Double) {
            let across = end.point.x - start.point.x
            let down = end.point.y - start.point.y
            let length = (across * across + down * down).squareRoot()
            self.init(start: start, end: end, length: length, normal: (-down / length * half, across / length * half))
        }
    }
#endif
