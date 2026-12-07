import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A making binds dependencies to the picture it makes` {}
}

#if CPU && Drawing
    import Dependency
    import Picture
    import Picture_Drawing

    extension `Picture CPU Tests`.`A making binds dependencies to the picture it makes` {
        typealias Tests = `Picture CPU Tests`

        /// The color a test making paints its square in.
        enum Paint: Dependency::Dependency<Never>.Key {
            typealias Value = Picture.Color

            static let liveValue = Picture.Color.white
            static let testValue = liveValue
        }

        /// A square in the paint in scope when it is made.
        static let square = Picture.Making { _ in
            @Dependency(Paint.self) var paint
            return [.fill(Tests.rectangle(0, 0, 4, 4), .solid(paint))]
        }

        static func made(_ making: Picture.Making) throws -> Picture {
            try Result { () throws(Typesetting.Error) -> Picture in try making.picture(Picture.Kept()) }.get()
        }

        @Test
        func `What a making binds holds when its picture is made, over what is in scope`() throws {
            let bound = Self.square.binding { $0[Paint.self] = .black }
            #expect(try Self.made(bound) == [.fill(Tests.rectangle(0, 0, 4, 4), .solid(.black))])
            let outer = try withDependencies {
                $0[Paint.self] = Picture.Color(hex: 0x336699)
            } operation: {
                (plain: try Self.made(Self.square), bound: try Self.made(bound))
            }
            #expect(outer.plain == [.fill(Tests.rectangle(0, 0, 4, 4), .solid(Picture.Color(hex: 0x336699)))])
            #expect(outer.bound == [.fill(Tests.rectangle(0, 0, 4, 4), .solid(.black))])
            #expect(try Self.made(Self.square) == [.fill(Tests.rectangle(0, 0, 4, 4), .solid(.white))])
        }
    }
#endif
