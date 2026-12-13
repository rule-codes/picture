extension Picture.Reading {
    struct Contour: Sendable, Hashable {
        var kinds: [Int]
        var points: [Double]
    }
}

extension Picture.Reading.Contour {
    init?(_ subpath: Picture.Plane.Path.Subpath, among known: Set<[Int]>? = nil) {
        var kinds: [Int] = []
        kinds.reserveCapacity(subpath.segments.count)
        for segment in subpath.segments {
            switch segment {
            case .line: kinds.append(1)
            case .bezier(let bezier): kinds.append(bezier.controlPoints.count)
            case .arc, .ellipticalArc: return nil
            }
        }
        if let known, !known.contains(kinds) { return nil }
        var points = [subpath.start[0], subpath.start[1]]
        points.reserveCapacity(2 + 2 * kinds.reduce(0, +))
        for segment in subpath.segments {
            switch segment {
            case .line(let line):
                points += [line.end[0], line.end[1]]

            case .bezier(let bezier):
                for point in bezier.controlPoints.dropFirst() { points += [point[0], point[1]] }

            case .arc, .ellipticalArc:
                return nil
            }
        }
        self.init(kinds: kinds, points: points)
    }
}
