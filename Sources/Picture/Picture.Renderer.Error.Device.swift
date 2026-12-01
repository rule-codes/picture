extension Picture.Renderer.Error {
    /// What a device the renderer draws on failed to do.
    public struct Device: Swift.Error, Sendable, Hashable {
        /// The call that failed, such as `makeBuffer(length: 4096)`.
        public let call: String

        /// What the device said of the failure, or nothing where it gives no reason.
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
