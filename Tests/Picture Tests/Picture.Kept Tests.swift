import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `What a picture's making keeps is made once for each type` {}
}

extension `Picture Tests`.`What a picture's making keeps is made once for each type` {
    final class Shapes {}

    final class Words {}

    @Test
    func `A value is made when it is first asked for, and given again after`() {
        let kept = Picture.Kept()
        var made = 0
        func shapes() -> Shapes {
            made += 1
            return Shapes()
        }
        let first = kept.value(make: shapes)
        #expect(kept.value(Shapes.self, make: shapes) === first)
        #expect(made == 1)
        _ = kept.value(make: Words.init)
        #expect(kept.value(make: shapes) === first)
        #expect(Picture.Kept().value(make: shapes) !== first)
    }
}
