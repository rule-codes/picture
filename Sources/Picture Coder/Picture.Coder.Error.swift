#if Coder
    public import Picture

    extension Picture.Coder {
        public enum Error: Swift.Error, Sendable, Hashable {
            case ended

            case unknown(case: UInt8, of: Swift.String)

            case invalid(Swift.String)

            case drawing(Swift.String)

            case unwritable(Swift.String)

            case trailing(Int)
        }
    }
#endif
