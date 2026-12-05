#if CPU
    import Bounding
    import Picture
    import Polygon
    import Ray

    extension Picture.Renderer.CPU {
        struct Solid {
            let hierarchy: Bounding.Hierarchy<Double>
            let triangles: [Polygon<Point<3, Double>>.Ngon<3>]
            let normals: [InlineArray<3, Vector<3, Double>>]
            let epsilon: Double
        }
    }

    extension Picture.Renderer.CPU.Solid {
        init(_ surfaces: [Picture.Renderer.CPU.Surface], eye: Matrix<4, 4, Double>) {
            var triangles: [Polygon<Point<3, Double>>.Ngon<3>] = []
            var normals: [InlineArray<3, Vector<3, Double>>] = []
            var boxes: [Bounding.Box<Double>] = []
            for surface in surfaces {
                let places = surface.corners.places
                triangles.append(Polygon<Point<3, Double>>.Ngon<3>(Point(coordinates: places[0]), Point(coordinates: places[1]), Point(coordinates: places[2])))
                normals.append([
                    Picture.Scene.Camera.direction(surface.corners.normals[0], through: eye),
                    Picture.Scene.Camera.direction(surface.corners.normals[1], through: eye),
                    Picture.Scene.Camera.direction(surface.corners.normals[2], through: eye),
                ])
                boxes.append(Bounding.Box(around: places[0], places[1], places[2]))
            }
            let size = boxes.dropFirst().reduce(boxes.first) { $0?.union($1) }.map { ($0.upper - $0.lower).length } ?? 1
            self.init(
                hierarchy: Bounding.Hierarchy(boxes),
                triangles: triangles,
                normals: normals,
                epsilon: Swift.max(size * 1e-7, 1e-12)
            )
        }

        func next(from origin: Vector<3, Double>, along direction: Vector<3, Double>, on side: Picture.Glass.Trace.Side) -> Picture.Glass.Trace.Interface? {
            let ray: Ray<Point<3, Double>, Vector<3, Double>>
            do throws(Line<Point<3, Double>, Vector<3, Double>>.Error) {
                ray = try Ray(origin: Point(coordinates: origin), direction: direction)
            } catch {
                return nil
            }
            func crossing(_ triangle: Int) -> (parameter: Double, weights: Vector<3, Double>)? {
                guard let crossing = triangles[triangle].intersection(with: ray), crossing.parameter > epsilon else { return nil }
                return crossing
            }
            guard
                let found = hierarchy.nearest(
                    from: origin,
                    along: direction,
                    hit: { triangle, before in
                        guard let crossing = crossing(triangle), crossing.parameter < before else { return nil }
                        return crossing.parameter
                    }
                ), let hit = crossing(found.primitive)
            else { return nil }
            let corners = normals[found.primitive]
            let mixed = corners[0].scaled(by: hit.weights[0]) + corners[1].scaled(by: hit.weights[1]) + corners[2].scaled(by: hit.weights[2])
            let length = mixed.length
            let normal = length > 0 ? mixed.scaled(by: 1 / length) : Vector([0, 0, 1])
            return .init(point: origin + direction.scaled(by: hit.parameter), normal: normal, distance: hit.parameter)
        }
    }
#endif
