extension Painter {
    /// An image's part at a pixel of a sheet that is a texture, times the share of the pixel its shape covers and
    /// the clip's share: what the GPU puts over the pixel by blending.
    ///
    /// It is handed what `Painter.Imaged` is handed, and reads the sheet's box only, not its pixels. The part's
    /// own sheet it reads as a texture, between its pixels and transparent beyond its edge, as
    /// `Painter.Sheet.sample(_:_:)` reads one on the heap.
    package struct Print: Shader.Fragment {
        let pictured: Painter.Pictured
        let winding: Painter.Winding
        let source: Shader.Texture

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            pictured = Painter.Pictured(arguments)
            winding = Painter.Winding(arguments.texture(0), arguments[11][0], arguments[12][0])
            source = arguments.texture(1)
        }
    }
}

extension Painter.Print {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let canvas = pictured.canvas
        let area = pictured.part.coverage.box
        let x = canvas.sheet.box.left &+ Int32(point.x.rounded(.down))
        let y = canvas.sheet.box.top &+ Int32(point.y.rounded(.down))
        let place = Shader.Place(column: UInt32(bitPattern: x &- area.left), row: UInt32(bitPattern: y &- area.top))
        let covered = winding.share(at: place) * canvas.share(x, y)
        guard covered > 0 else { return .zero }
        let read = pictured.part.map.centre(x, y)
        let columns = pictured.part.sheet.box.columns
        let rows = pictured.part.sheet.box.bottom &- pictured.part.sheet.box.top
        guard read[0].isFinite, read[1].isFinite, columns > 0, rows > 0 else { return .zero }
        let pixel = Painter.bilinear(read[0] - 0.5, read[1] - 0.5) { column, row in
            guard column >= 0, column < columns, row >= 0, row < rows else { return .transparent }
            return Painter.Pixel(source.read(at: Shader.Place(column: UInt32(bitPattern: column), row: UInt32(bitPattern: row))))
        }
        return pixel.composited(over: .transparent, coverage: covered).vector
    }
}
