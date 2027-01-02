#if PNG
    public import Picture

    extension Picture.PNG {
        public enum Error: Swift.Error, Hashable {
            case encoding

            case index

            case size
        }
    }
#endif
