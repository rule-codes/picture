extension Noise.Grain where N == 2 {
    @inlinable
    public static func pixel<Component: BinaryFloatingPoint>(
        _ pixel: W3C.Compositing.Premultiplied<Component>,
        change: Component
    ) -> W3C.Compositing.Premultiplied<Component> {
        let change = change * pixel.alpha
        return W3C.Compositing.Premultiplied(
            color: pixel.color.map { Swift.min(Swift.max($0 + change, 0), Swift.max($0, pixel.alpha)) },
            alpha: pixel.alpha
        )
    }
}
