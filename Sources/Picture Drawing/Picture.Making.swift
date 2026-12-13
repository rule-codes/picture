#if Drawing
    public import Dependency
    public import Picture

    extension Picture.Making {
        public func binding(_ update: @escaping @Sendable (inout __Dependency.Values) -> Void) -> Picture.Making {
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
