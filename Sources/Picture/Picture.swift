public import Geometry
public import Matrix
public import Studio
public import W3C_Compositing

public struct Picture: Sendable, Hashable {
    public var elements: [Element]

    public init(_ elements: [Element] = []) {
        self.elements = elements
    }
}

extension Picture {
    public typealias Plane = Geometry<Double, Space>

    public typealias Transform = Matrix<2, 3, Double>

    public typealias Pixel = W3C.Compositing.Premultiplied<Float>

    public typealias Studio = Studio::Studio<3, Double>
}

extension Picture {
    public static var empty: Self { Self() }

    public func appending(_ other: Self) -> Self {
        Self(elements + other.elements)
    }
}

extension Picture {
    public func glow(deviation: Double, strength: Float = 1, sparing mask: Self = .empty) -> Self {
        guard strength != 0 else { return self }
        let blurred = Layer(self, effects: [.blur(Effect.Blur(deviation: deviation))], opacity: strength, operator: .lighter)
        guard !mask.elements.isEmpty else { return appending([.layer(blurred)]) }
        let light: Self = [
            .layer(Layer(self, effects: [.blur(Effect.Blur(deviation: deviation))])),
            .layer(Layer(mask, operator: .destinationOut)),
        ]
        return appending([.layer(Layer(light, opacity: strength, operator: .lighter))])
    }

    public func backdrop(_ effects: [Effect], clip: Clip) -> Self {
        appending([
            .group(Group([.layer(Layer(self, effects: effects, operator: .copy))], clip: clip))
        ])
    }
}

extension Picture {
    public func bloom(
        in rectangle: Plane.Rectangle,
        threshold: Effect.Threshold = Effect.Threshold(),
        deviation: Double = 24,
        octaves: Cardinal = 3,
        strength: Float = 1,
        scale: Double = 1,
        resolution: Double = 0.5
    ) -> Self {
        let count = Int(clamping: octaves)
        return lit(passes: count, in: rectangle, strength: strength, scale: scale, resolution: resolution) { octave in
            [Effect.threshold(threshold), .blur(Effect.Blur(deviation: deviation / Double(1 << Swift.min(octave, 62))))]
        }
    }

    public func rays(
        from center: Plane.Point<2>,
        in rectangle: Plane.Rectangle,
        threshold: Effect.Threshold = Effect.Threshold(),
        length: Double = 0.5,
        streaks: Cardinal = 4,
        strength: Float = 1,
        scale: Double = 1,
        resolution: Double = 0.5
    ) -> Self {
        let count = length == 0 ? 0 : Int(clamping: streaks)
        return lit(passes: count, in: rectangle, strength: strength, scale: scale, resolution: resolution) { streak in
            [Effect.threshold(threshold), .zoom(Effect.Zoom(center: center, amount: length * (Double(streak) + 1) / Double(count)))]
        }
    }

    func lit(
        passes count: Int,
        in rectangle: Plane.Rectangle,
        strength: Float,
        scale: Double,
        resolution: Double,
        effects: (_ pass: Int) -> [Effect]
    ) -> Self {
        let kept = Element.image(self, in: rectangle, scale: scale)
        guard count > 0, strength != 0 else { return [kept] }
        let share = 1 / Float(count)
        let source: Self = [kept]
        let light = Self((0..<count).map { .layer(Layer(source, effects: effects($0), opacity: share, operator: .lighter)) })
        let spread = Element.image(light, in: rectangle, scale: scale * resolution)
        return [kept, .layer(Layer([spread], opacity: strength, operator: .lighter))]
    }

    static func area(_ rectangle: Plane.Rectangle) -> Plane.Path {
        Plane.Path(rectangle)
    }
}

extension Picture {
    public static func mean(of pictures: [Self]) -> Self {
        guard pictures.count > 1 else { return pictures.first ?? .empty }
        let share = 1 / Float(pictures.count)
        return [.layer(Layer(Self(pictures.map { .layer(Layer($0, opacity: share, operator: .lighter)) })))]
    }

    public static func exposure<Failure: Swift.Error>(
        samples: Cardinal,
        _ picture: (_ fraction: Double) throws(Failure) -> Self
    ) throws(Failure) -> Self {
        let count = Int(clamping: samples)
        if count == 1 { return try picture(0.5) }
        var pictures: [Self] = []
        pictures.reserveCapacity(Swift.min(count, 1024))
        for sample in 0..<count {
            pictures.append(try picture((Double(sample) + 0.5) / Double(count)))
        }
        return mean(of: pictures)
    }
}

extension Picture {
    public func drafted(at fraction: Double) -> Self {
        guard fraction > 0, fraction.isFinite, fraction != 1 else { return self }
        return Self(
            elements.map { element in
                switch element {
                case .shape(var shape):
                    if case .image(let image) = shape.fill?.paint { shape.fill?.paint = .image(image.drafted(at: fraction)) }
                    if case .image(let image) = shape.stroke?.paint { shape.stroke?.paint = .image(image.drafted(at: fraction)) }
                    return .shape(shape)

                case .group(var group):
                    group.content = group.content.drafted(at: fraction)
                    return .group(group)

                case .layer(var layer):
                    layer.content = layer.content.drafted(at: fraction)
                    return .layer(layer)

                case .sprites, .scene, .pane:
                    return element
                }
            }
        )
    }
}

extension Picture: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: Element...) {
        self.init(elements)
    }
}
