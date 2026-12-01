#if Coder
    public import Picture

    extension Picture.Sprites: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.count(Cardinal(UInt(sprites.count)))
            for sprite in sprites {
                writer.point(sprite.center)
                writer.double(sprite.radius)
                writer.color(sprite.color)
            }
            switch profile {
            case .hard: writer.tag(0)
            case .soft: writer.tag(1)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let sprites = try reader.many(least: 40) { (reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) in
                let center = try reader.point()
                let radius = try reader.double()
                return Sprite(center: center, radius: radius, color: try reader.color())
            }
            let profile: Profile
            switch try reader.tag() {
            case 0: profile = .hard
            case 1: profile = .soft
            case let other: throw .unknown(case: other, of: "Picture.Sprites.Profile")
            }
            self.init(sprites, profile: profile)
        }
    }
#endif
