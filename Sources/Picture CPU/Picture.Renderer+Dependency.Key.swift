#if CPU
    public import Dependency
    public import Picture

    extension Picture.Renderer: Dependency.Key {
        public static var liveValue: Self { .cpu }
    }
#endif
