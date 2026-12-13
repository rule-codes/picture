public import W3C_Compositing

extension Picture {
    public struct Layer: Sendable, Hashable {
        public var content: Picture
        public var effects: [Effect]
        public var opacity: Float
        public var blend: W3C.Compositing.BlendMode
        public var `operator`: W3C.Compositing.Operator

        public init(
            _ content: Picture,
            effects: [Effect] = [],
            opacity: Float = 1,
            blend: W3C.Compositing.BlendMode = .normal,
            operator: W3C.Compositing.Operator = .sourceOver
        ) {
            self.content = content
            self.effects = effects
            self.opacity = opacity
            self.blend = blend
            self.operator = `operator`
        }
    }
}

extension Picture.Layer {
    public func composited(_ sheet: Picture.Pixel, over backdrop: Picture.Pixel) -> Picture.Pixel {
        let pixel = sheet.composited(over: backdrop, operator: `operator`, blend: blend, coverage: opacity)
        guard `operator` == .lighter, pixel.alpha > 1 else { return pixel }
        return Picture.Pixel(color: pixel.color, alpha: 1)
    }
}
