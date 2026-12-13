public import Noise

extension Picture.Effect.Displacement {
    public struct Caches: Sendable {
        public var across: Noise<3, Double>.Cache
        public var down: Noise<3, Double>.Cache

        public init() {
            across = .init()
            down = .init()
        }
    }
}
