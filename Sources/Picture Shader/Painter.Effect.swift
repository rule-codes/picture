package import Numeric

extension Painter {
    package enum Effect {}
}

extension Painter.Effect {
    @inline(__always)
    package static func swirled<Scalar: BinaryFloatingPoint & Numeric.Transcendental>(
        _ across: Scalar,
        _ down: Scalar,
        radius: Scalar,
        angle: Scalar
    ) -> (across: Scalar, down: Scalar)? {
        let distance = (across * across + down * down).squareRoot()
        guard radius > 0, distance < radius else { return nil }
        let whole: Scalar = 1
        let rest = whole - distance / radius
        let turn = angle * rest * rest
        guard turn != 0, turn.isFinite else { return nil }
        let cosine = Scalar.cos(-turn)
        let sine = Scalar.sin(-turn)
        return (across * cosine - down * sine, across * sine + down * cosine)
    }

    @inline(__always)
    package static func place<Scalar: BinaryFloatingPoint & Numeric.Transcendental>(
        _ across: Scalar,
        _ down: Scalar,
        segments: Int,
        rotation: Scalar
    ) -> (radius: Scalar, turned: Scalar, within: Scalar, sector: Scalar)? {
        guard segments > 0 else { return nil }
        let radius = (across * across + down * down).squareRoot()
        guard radius > 0, radius.isFinite else { return nil }
        let halves: Scalar = 2
        let sector = halves * Scalar.pi / Scalar(segments)
        let turned = Scalar.atan2(down, across) - rotation
        let within = turned - (turned / sector).rounded(.down) * sector
        return (radius, turned, within, sector)
    }

    @inline(__always)
    package static func folded<Scalar: BinaryFloatingPoint & Numeric.Transcendental>(
        radius: Scalar,
        within: Scalar,
        sector: Scalar,
        rotation: Scalar
    ) -> (across: Scalar, down: Scalar) {
        let angle = (within > sector / 2 ? sector - within : within) + rotation
        return (radius * Scalar.cos(angle), radius * Scalar.sin(angle))
    }

    @inline(__always)
    package static func mirror<Scalar: BinaryFloatingPoint & Numeric.Transcendental>(radius: Scalar, within: Scalar, sector: Scalar) -> Scalar {
        let half = sector / 2
        let folded = within > half ? sector - within : within
        let angle = Swift.min(folded, half - folded)
        return angle < Scalar.pi / 2 ? radius * Scalar.sin(angle) : radius
    }

    @inline(__always)
    package static func spoke<Scalar: BinaryFloatingPoint>(distance: Scalar, odd: Bool, footprint: Scalar) -> Scalar {
        guard footprint > 0 else { return odd ? 1 : 0 }
        let half: Scalar = 1 / 2
        return Swift.min(Swift.max((odd ? distance : -distance) / footprint + half, 0), 1)
    }

    @inline(__always)
    package static func seam<Scalar: BinaryFloatingPoint>(distance: Scalar, width: Scalar, footprint: Scalar) -> Scalar {
        let half = width / 2
        guard footprint > 0 else { return distance <= half ? 1 : 0 }
        let overlap = Swift.min(distance + footprint / 2, half) - Swift.max(distance - footprint / 2, -half)
        return Swift.min(Swift.max(overlap / footprint, 0), 1)
    }

    @inline(__always)
    package static func folded<Scalar: BinaryFloatingPoint, Value>(
        _ x: Scalar,
        _ y: Scalar,
        holds: (_ x: Scalar, _ y: Scalar) -> Bool,
        value: (_ column: Int, _ row: Int) -> Value,
        mixing: (Value, Value, Scalar) -> Value
    ) -> Value? {
        let whole: Scalar = 1
        let half: Scalar = 1 / 2
        let left = (x - half).rounded(.down)
        let top = (y - half).rounded(.down)
        let far: Scalar = 0x1p30
        guard left.magnitude < far, top.magnitude < far else { return nil }
        let across = x - half - left
        let down = y - half - top
        var mean: Value?
        var total: Scalar = 0
        var weighty = 0
        var kept = 0
        var tap = 0
        while tap < 4 {
            let stepX: Scalar = tap & 1 == 0 ? 0 : 1
            let stepY: Scalar = tap >> 1 == 0 ? 0 : 1
            tap &+= 1
            let weight = (stepX > 0 ? across : whole - across) * (stepY > 0 ? down : whole - down)
            guard weight > 0 else { continue }
            weighty &+= 1
            guard holds(left + stepX + half, top + stepY + half) else { continue }
            kept &+= 1
            let pixel = value(Int(left + stepX), Int(top + stepY))
            total += weight
            mean = mean.map { mixing($0, pixel, weight / total) } ?? pixel
        }
        guard kept > 0, kept < weighty else { return nil }
        return mean
    }
}
