extension Painter {
    /// The picture behind a glass, clear and frosted to up to four levels.
    struct Behind {
        let before: Painter.Sheet
        let first: Shader.Buffer<SIMD4<Float16>>
        let second: Shader.Buffer<SIMD4<Float16>>
        let third: Shader.Buffer<SIMD4<Float16>>
        let fourth: Shader.Buffer<SIMD4<Float16>>
        let levels: Shader.Buffer<SIMD4<Int32>>
    }
}

extension Painter.Behind {
    @inline(always)
    private func pixel(_ which: Int32, _ place: Int32) -> Painter.Pixel {
        switch which {
        case 0: Painter.Pixel(first[place])
        case 1: Painter.Pixel(second[place])
        case 2: Painter.Pixel(third[place])
        case 3: Painter.Pixel(fourth[place])
        default: Painter.Pixel(before.pixels[place])
        }
    }

    /// A sheet read bilinearly, the nearest pixel beyond its edge.
    @inline(always)
    private func extended(_ which: Int32, _ columns: Int32, _ rows: Int32, _ x: Float, _ y: Float) -> Painter.Pixel {
        guard columns > 0, rows > 0 else { return .transparent }
        let across = Swift.min(Swift.max(x - 0.5, -1), Float(columns))
        let down = Swift.min(Swift.max(y - 0.5, -1), Float(rows))
        @inline(always)
        func held(_ place: Int32, _ count: Int32) -> Int32 { Swift.min(Swift.max(place, 0), count &- 1) }
        return Painter.bilinear(across, down) { column, row in pixel(which, held(row, rows) &* columns &+ held(column, columns)) }
    }

    /// What is behind at a place, by a level's frost, as much of it as `frosting`.
    @inline(always)
    func read(_ level: Int32, _ x: Float, _ y: Float, frosting: Float) -> Painter.Pixel {
        guard level >= 0, x.isFinite, y.isFinite else { return .transparent }
        let box = levels[3 &* level]
        let valid = levels[3 &* level &+ 1]
        let size = levels[3 &* level &+ 2]
        let heldX = Swift.min(Swift.max(x, Float(valid.x) + 0.5), Float(valid.z) - 0.5)
        let heldY = Swift.min(Swift.max(y, Float(valid.y) + 0.5), Float(valid.w) - 0.5)
        let frost = extended(level, size.x, size.y, (heldX - Float(box.x)) / Float(size.z), (heldY - Float(box.y)) / Float(size.z))
        guard size.w != 0, frosting < 1 else { return frost }
        let sharp = extended(4, before.box.columns, before.box.rows, x - Float(before.box.left), y - Float(before.box.top))
        return sharp.interpolated(to: frost, at: Swift.max(frosting, 0))
    }
}
