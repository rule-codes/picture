#if Drawing
    public import Dependency
    public import Picture

    extension Picture.Drawing {
        enum Dependency: Dependency::Dependency<Never>.Key {}
    }

    extension Picture.Drawing.Dependency {
        typealias Value = Picture.Drawing

        static let liveValue = Picture.Drawing.absent
        static let testValue = liveValue
    }

    extension Picture.Drawing {
        /// The answer that draws nothing, keeps nothing and fails with `.absent`: what is in effect until a launch chooses one.
        public static var absent: Self {
            Self(
                make: { input throws(Typesetting.Error) in try input.making.picture(Picture.Kept()) },
                draw: { _ throws(Picture.Renderer.Error) in throw .absent }
            )
        }
    }

    extension Dependency::Dependency<Never>.Values {
        /// The answer to "draw this picture" in effect.
        public var drawing: Picture.Drawing {
            get { self[Picture.Drawing.Dependency.self] }
            set { self[Picture.Drawing.Dependency.self] = newValue }
        }
    }
#endif
