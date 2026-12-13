public import Typesetting

extension Picture {
    public struct Making: Sendable {
        public var picture: @Sendable (Kept) throws(Typesetting.Error) -> Picture

        public init(_ picture: @escaping @Sendable (Kept) throws(Typesetting.Error) -> Picture) {
            self.picture = picture
        }
    }
}
