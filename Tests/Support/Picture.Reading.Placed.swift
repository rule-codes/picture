extension Picture.Reading {
    /// A character found in a picture: its origin in picture space, the direction of its baseline at unit length,
    /// its size and advance.
    struct Placed: Sendable {
        var scalar: Unicode.Scalar
        var x: Double
        var y: Double
        var direction: (x: Double, y: Double)
        var size: Double
        var advance: Double
    }
}

extension Picture.Reading.Placed {
    /// How far the origin lies across the baseline's direction.
    var baseline: Double {
        -direction.y * x + direction.x * y
    }

    /// How far the origin lies along the baseline's direction.
    var along: Double {
        direction.x * x + direction.y * y
    }

    /// Whether another character's baseline runs the same way as this one's, to within about a hundredth of a
    /// radian: the sine of the angle between them under 0.01, and its cosine positive.
    func turned(as other: Self) -> Bool {
        let cosine = direction.x * other.direction.x + direction.y * other.direction.y
        let sine = direction.x * other.direction.y - direction.y * other.direction.x
        return cosine > 0 && abs(sine) < 0.01
    }
}
