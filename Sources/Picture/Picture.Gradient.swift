import Standard_Library_Extensions

extension Picture {
    public struct Gradient: Sendable {
        public var stops: [Stop] {
            didSet { ramp = Ramp(stops: stops) }
        }

        private(set) var ramp: Ramp

        public init(_ stops: [Stop]) {
            self.stops = stops
            self.ramp = Ramp(stops: stops)
        }
    }
}

extension Picture.Gradient: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        first.stops == second.stops
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(stops)
    }
}

extension Picture.Gradient {
    public init(evenly colors: [Picture.Color]) {
        let last = Swift.max(colors.indices.last ?? 0, 1)
        self.init(colors.enumerated().map { Stop(offset: Float($0.offset) / Float(last), color: $0.element) })
    }
}

extension Picture.Gradient {
    public func pixel(at parameter: Float) -> Picture.Pixel {
        ramp.pixel(at: parameter)
    }

    public func color(at parameter: Float) -> Picture.Color {
        guard let place = ramp.place(of: parameter) else { return .clear }
        guard place.from != place.to, place.fraction != 0 else { return Ramp.entry(of: place.from, in: stops).color }
        return Picture.Color(Ramp.entry(of: place.from, in: ramp.pixels).interpolated(to: Ramp.entry(of: place.to, in: ramp.pixels), at: place.fraction))
    }
}

extension Picture.Gradient {
    public static func falloff(at distance: Double, core: Double) -> Double {
        guard distance > 0 else { return distance.isNaN ? 0 : 1 }
        guard distance < 1 else { return 0 }
        let square = distance * distance
        let window = (1 - square) * (1 - square) * (1 - square)
        guard core > 0 else { return window }
        return window / (1 + square / (core * core))
    }

    public static func falloff(_ color: Picture.Color, core: Double = 0.25, stops: Cardinal = 32) -> Self {
        let count = Swift.max(Int(clamping: stops), 2)
        return Self(
            (0..<count).map { step in
                let along = Double(step) / Double(count - 1)
                let offset = along * along
                return Stop(offset: Float(offset), color: color.faded(by: Float(falloff(at: offset, core: core))))
            }
        )
    }
}

extension Picture.Gradient {
    public func oklab(steps: Cardinal) -> Self {
        let count = Int(clamping: steps)
        guard count > 1, let first = stops.first else { return self }
        var result: [Stop] = [first]
        var previous = first
        var floor = first.offset
        for stop in stops.dropFirst() {
            let offset = Swift.max(stop.offset, floor)
            if offset > floor {
                let (from, low) = (previous.color, floor)
                result.append(
                    contentsOf: (1..<count).map { step in
                        let share = Double(step) / Double(count)
                        return Stop(offset: low.interpolated(to: offset, at: Float(share)), color: from.interpolated(inOklabTo: stop.color, at: share))
                    }
                )
            }
            result.append(stop)
            previous = stop
            floor = offset
        }
        return Self(result)
    }
}
