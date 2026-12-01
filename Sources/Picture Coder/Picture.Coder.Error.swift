#if Coder
    public import Picture

    extension Picture.Coder {
        /// Why a picture's bytes could not be written or read back.
        public enum Error: Swift.Error, Sendable, Hashable {
            /// The bytes ended inside a value.
            case ended

            /// A case byte that is no case of the type named.
            case unknown(case: UInt8, of: Swift.String)

            /// A value that its type does not take, such as a count beyond what remains or a text that is not
            /// UTF-8, named by what it was to be.
            case invalid(Swift.String)

            /// A drawing whose kind this coder was not given.
            case drawing(Swift.String)

            /// An image drawn from a drawing that has no canonical form, named by its type.
            case unwritable(Swift.String)

            /// Bytes left over after the picture, so many of them.
            case trailing(Int)
        }
    }
#endif
