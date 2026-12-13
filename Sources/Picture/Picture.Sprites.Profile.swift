extension Picture.Sprites {
    public enum Profile: Sendable, Hashable, CaseIterable {
        case hard

        case soft
    }
}

extension Picture.Sprites.Profile {
    public func coverage(at distance: Float) -> Float {
        guard distance < 1 else { return 0 }
        switch self {
        case .hard:
            return 1

        case .soft:
            let rest = 1 - distance * distance
            return rest * rest
        }
    }
}
