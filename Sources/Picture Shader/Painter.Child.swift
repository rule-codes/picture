import Matrix

extension Painter {
    package struct Child {
        let words: Shader.Buffer<SIMD4<Float>>
        let whole: Shader.Buffer<SIMD4<Int32>>
        let seeds: Shader.Buffer<SIMD2<UInt64>>
        let number: Int32

        @inline(always)
        init(_ arguments: Shader.Arguments, _ buffer: Int32, number: Int32 = 0) {
            words = arguments[buffer]
            whole = arguments[buffer]
            seeds = arguments[buffer]
            self.number = number
        }
    }
}

extension Painter.Child {
    static var span: Int32 { 20 }

    @inline(always)
    private func float(_ place: Int32) -> SIMD4<Float> { words[number &* Self.span &+ place] }
    @inline(always)
    private func int(_ place: Int32) -> SIMD4<Int32> { whole[number &* Self.span &+ place] }

    @inline(always)
    var box: Painter.Box { Painter.Box(int(0)) }
    @inline(always)
    var modes: SIMD4<Int32> { int(1) }
    @inline(always)
    var map: Matrix<2, 3, Float> { Matrix<2, 3, Float>(float(2), float(3)) }
    @inline(always)
    var maskBox: Painter.Box { Painter.Box(int(4)) }
    @inline(always)
    var maskMap: Matrix<2, 3, Float> { Matrix<2, 3, Float>(float(5), float(6)) }
    @inline(always)
    var coverBox: Painter.Box { Painter.Box(int(7)) }
    @inline(always)
    var grainMap: Matrix<2, 3, Float> { Matrix<2, 3, Float>(float(8), float(9)) }
    @inline(always)
    var counts: SIMD4<Int32> { int(18) }
    @inline(always)
    var mode: Painter.Mode { Painter.Mode(modes.x, modes.y, float(19).x) }

    @inline(always)
    func grained(_ pixel: Painter.Pixel, _ x: Int32, _ y: Int32) -> Painter.Pixel {
        let count = counts.y
        guard count > 0 else { return pixel }
        let point = grainMap.centre(x, y)
        var pixel = pixel
        @inline(always)
        func grain(_ which: Int32) {
            guard which < count else { return }
            let shape = float(10 &+ which)
            let seed = seeds[number &* Self.span &+ 14 &+ which]
            pixel = Painter.Grain.pixel(pixel, at: point, size: shape.x, amount: shape.y, seed: Threefry.Key(seed.x, seed.y))
        }
        grain(0)
        grain(1)
        grain(2)
        grain(3)
        return pixel.stored
    }

    @inline(always)
    func folded(_ sheet: Shader.Buffer<SIMD4<Float16>>, veil: Shader.Buffer<SIMD4<Float16>>, cover: Shader.Buffer<Float>, _ x: Int32, _ y: Int32) -> Painter.Pixel {
        let box = box
        guard box.contains(x, y) else { return .transparent }
        var pixel = Painter.Pixel(sheet[box.index(x, y)])
        if counts.x != 0 {
            let part = Painter.Part(coverage: Painter.Coverage(cover, coverBox), sheet: Painter.Sheet(veil, maskBox), map: maskMap)
            pixel = part.put(over: .transparent, x, y).composited(over: pixel, operator: .destinationIn).stored
        }
        return grained(pixel, x, y)
    }

    @inline(always)
    func put(over under: Painter.Pixel, _ sheet: Shader.Buffer<SIMD4<Float16>>, veil: Shader.Buffer<SIMD4<Float16>>, cover: Shader.Buffer<Float>, _ x: Int32, _ y: Int32) -> Painter.Pixel {
        let modes = modes
        if modes.z == 1 {
            return Painter.Part(coverage: Painter.Coverage(cover, coverBox), sheet: Painter.Sheet(sheet, box), map: map).put(over: under, x, y)
        }
        if modes.w != 0, !box.contains(x, y) { return under }
        return mode.put(folded(sheet, veil: veil, cover: cover, x, y), over: under).stored
    }
}
