internal import Picture_Shader

extension Picture.Gradient {
    /// A gradient made ready to be read many times, the same way by the renderer in pure Swift and on the GPU:
    /// each stop's offset held at least the one before it, one over each gap from the stop before (0 for the
    /// first), and the stops' colours as working pixels, taken out of sRGB once. `pixel(at:)` is the gradient's
    /// own, bit for bit.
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
            for offset in stops.map(\.offset) {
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
    /// Where a parameter falls among the stops: the stop it goes from, the stop it goes to and how far it is
    /// between them, as `Painter.Ramp.value` reads them; a stop alone has itself as both ends and no way to go.
    /// Nil when there are no stops.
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

    /// The pixel at a parameter.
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
