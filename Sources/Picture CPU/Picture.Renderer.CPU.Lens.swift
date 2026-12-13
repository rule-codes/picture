#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Lens {
            let projection: Projection<Double>
            let viewport: Projection<Double>.Viewport?
            let transform: Picture.Transform
            let map: Picture.Transform

            let converging: Bool
        }
    }

    extension Picture.Renderer.CPU.Lens {
        init(_ scene: Picture.Scene, _ transform: Picture.Transform) {
            let projection = scene.camera.projection
            self.init(
                projection: projection,
                viewport: Picture.Scene.viewport(of: scene.viewport),
                transform: transform,
                map: transform,
                converging: projection.kind == .perspective
            )
        }

        func sight(through place: Vector<3, Double>) -> Vector<3, Double> {
            guard converging else { return Vector([0, 0, -1]) }
            let length = place.length
            guard length > 0, length.isFinite else { return Vector([0, 0, -1]) }
            return Vector([place[0] / length, place[1] / length, place[2] / length])
        }

        @inline(__always)
        func raster(of place: Vector<3, Double>) -> (x: Double, y: Double)? {
            guard !converging || place[2] < 0, let viewport,
                let normalized = projection.normalized(Point(x: place[0], y: place[1], z: place[2]))
            else { return nil }
            let point = viewport.point(Point(x: normalized.x, y: normalized.y))
            let mapped = map.applied(to: Vector([point.x, point.y]))
            let moved = (mapped[0], mapped[1])
            guard moved.0.isFinite, moved.1.isFinite else { return nil }
            return moved
        }

        func faces(_ places: InlineArray<3, Vector<3, Double>>, _ normals: InlineArray<3, Vector<3, Double>>) -> Bool {
            let mean = normals[0] + normals[1] + normals[2]
            var flat = (places[1] - places[0]).cross(places[2] - places[0])
            if flat.dot(mean) < 0 { flat = .zero - flat }
            if flat == .zero { flat = mean }
            let centre: Vector<3, Double> = (places[0] + places[1] + places[2]).map { $0 / 3 }
            let sight = sight(through: centre)
            return flat.dot(sight) < 0
        }
    }
#endif
