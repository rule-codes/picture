internal import Picture_Shader

extension Picture.Gradient {
    public struct Ramp: Sendable, Hashable {
        public let bounds: [Float]
        public let reciprocals: [Float]
        public let pixels: [Picture.Pixel]

        public init(_ gradient: Picture.Gradient) {
            self = gradient.ramp
        }

        init(stops: [Picture.Gradient.Stop]) {
            var bounds: [Float] = []
            var reciprocals: [Float] = []
            bounds.reserveCapacity(stops.count)
            reciprocals.reserveCapacity(stops.count)
            for stop in stops {
                let offset = stop.offset
                guard let previous = bounds.last else {
                    bounds.append(offset)
                    reciprocals.append(0)
                    continue
                }
                let bound = Swift.max(offset, previous)
                reciprocals.append(1 / (bound - previous))
                bounds.append(bound)
            }
            self.bounds = bounds
            self.reciprocals = reciprocals
            self.pixels = stops.map(\.color.pixel)
        }
    }
}

extension Picture.Gradient.Ramp {
    public func place(of parameter: Float) -> (from: Int, to: Int, fraction: Float)? {
        guard !pixels.isEmpty else { return nil }
        return Painter.Ramp.value(
            at: parameter,
            count: Int32(pixels.count),
            empty: (from: 0, to: 0, fraction: Float(0)),
            bound: { bounds[Int($0)] },
            reciprocal: { reciprocals[Int($0)] },
            value: { (from: Int($0), to: Int($0), fraction: Float(0)) },
            mixing: { (from: $0.from, to: $1.from, fraction: $2) }
        )
    }

    public func pixel(at parameter: Float) -> Picture.Pixel {
        Painter.Ramp.value(
            at: parameter,
            count: Int32(pixels.count),
            empty: .transparent,
            bound: { bounds[Int($0)] },
            reciprocal: { reciprocals[Int($0)] },
            value: { pixels[Int($0)] },
            mixing: { $0.interpolated(to: $1, at: $2) }
        )
    }
}
