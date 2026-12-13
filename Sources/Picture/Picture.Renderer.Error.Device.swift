extension Picture.Renderer.Error {
    public struct Device: Swift.Error, Sendable, Hashable {
        public let call: String

        public let reason: String?

        public init(_ call: String, reason: String? = nil) {
            self.call = call
            self.reason = reason
        }
    }
}

extension Picture.Renderer.Error.Device: CustomStringConvertible {
    public var description: String {
        reason.map { "\(call): \($0)" } ?? "\(call) gave nothing"
    }
}
