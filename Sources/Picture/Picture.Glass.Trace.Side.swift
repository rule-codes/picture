extension Picture.Glass.Trace {
    /// Which side of a glass's surface a ray travels on when the trace asks where it meets the surface next.
    public enum Side: Sendable, Hashable {
        /// Within the glass, bound for the surface it leaves by.
        case inside

        /// In the open, bound for the surface it may enter again.
        case outside
    }
}
