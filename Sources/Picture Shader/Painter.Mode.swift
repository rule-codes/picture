extension Painter {
    /// How a layer's sheet is put down: its operator, its blend and its opacity.
    package struct Mode {
        let `operator`: W3C.Compositing.Operator
        let blend: W3C.Compositing.BlendMode
        let opacity: Float

        @inline(always)
        init(_ operator: Int32, _ blend: Int32, _ opacity: Float) {
            self.operator = W3C.Compositing.Operator(shader: `operator`)
            self.blend = W3C.Compositing.BlendMode(shader: blend)
            self.opacity = opacity
        }
    }
}

extension Painter.Mode {
    /// A pixel over what was there; light added to light holds its alpha to one.
    func put(_ pixel: Painter.Pixel, over backdrop: Painter.Pixel) -> Painter.Pixel {
        var put = pixel.composited(over: backdrop, operator: `operator`, blend: blend, coverage: opacity)
        if `operator` == .lighter, put.alpha > 1 { put.alpha = 1 }
        return put
    }
}

extension W3C.Compositing.Operator {
    /// The operator a kernel numbers so.
    @inline(always)
    init(shader number: Int32) {
        switch number {
        case 0: self = .clear
        case 1: self = .copy
        case 2: self = .destination
        case 3: self = .sourceOver
        case 4: self = .destinationOver
        case 5: self = .sourceIn
        case 6: self = .destinationIn
        case 7: self = .sourceOut
        case 8: self = .destinationOut
        case 9: self = .sourceAtop
        case 10: self = .destinationAtop
        case 11: self = .xor
        default: self = .lighter
        }
    }
}

extension W3C.Compositing.BlendMode {
    /// The blend mode a kernel numbers so.
    @inline(always)
    init(shader number: Int32) {
        switch number {
        case 1: self = .multiply
        case 2: self = .screen
        case 3: self = .overlay
        case 4: self = .darken
        case 5: self = .lighten
        case 6: self = .colorDodge
        case 7: self = .colorBurn
        case 8: self = .hardLight
        case 9: self = .softLight
        case 10: self = .difference
        case 11: self = .exclusion
        case 12: self = .hue
        case 13: self = .saturation
        case 14: self = .color
        case 15: self = .luminosity
        default: self = .normal
        }
    }
}
