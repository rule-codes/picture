#if Drawing
    public import Dependencies
    public import Picture

    extension Picture.Making {
        /// This making, its picture made with `update` laid over the dependencies in scope when it is made.
        public func binding(_ update: @escaping @Sendable (inout __DependencyValues) -> Void) -> Picture.Making {
            let making = self
            return Picture.Making { kept throws(Typesetting.Error) in
                let made = withDependencies(update) {
                    Result { () throws(Typesetting.Error) -> Picture in try making.picture(kept) }
                }
                return try made.get()
            }
        }
    }
#endif
