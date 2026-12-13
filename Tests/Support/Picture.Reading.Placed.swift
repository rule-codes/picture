extension Picture.Reading {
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
    var baseline: Double {
        -direction.y * x + direction.x * y
    }

    var along: Double {
        direction.x * x + direction.y * y
    }

    func turned(as other: Self) -> Bool {
        let cosine = direction.x * other.direction.x + direction.y * other.direction.y
        let sine = direction.x * other.direction.y - direction.y * other.direction.x
        return cosine > 0 && abs(sine) < 0.01
    }
}
