public import Typesetting

extension Picture {
    /// How a picture is made, with what is kept from the pictures made before: a pure function of what it holds,
    /// whatever is kept.
    public struct Making: Sendable {
        public var picture: @Sendable (Kept) throws(Typesetting.Error) -> Picture

        public init(_ picture: @escaping @Sendable (Kept) throws(Typesetting.Error) -> Picture) {
            self.picture = picture
        }
    }
}
