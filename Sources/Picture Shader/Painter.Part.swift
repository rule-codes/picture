import Matrix

extension Painter {
    /// An image's part: its sheet, the map from raster space to the sheet's own, and the share of each pixel it covers.
    package struct Part {
        let coverage: Painter.Coverage
        let sheet: Painter.Sheet
        let map: Matrix<2, 3, Float>
    }
}

extension Painter.Part {
    /// The sheet's pixel where the map puts a pixel's centre.
    @inline(always)
    func source(_ x: Int32, _ y: Int32) -> Painter.Pixel {
        let read = map.centre(x, y)
        return sheet.sample(read[0] + Float(sheet.box.left), read[1] + Float(sheet.box.top))
    }

    /// The part over a pixel, as a pass would store it; the pixel itself where nothing covers it.
    @inline(always)
    func put(over backdrop: Painter.Pixel, _ x: Int32, _ y: Int32) -> Painter.Pixel {
        let covered = coverage[x, y]
        return covered > 0 ? source(x, y).composited(over: backdrop, coverage: covered).stored : backdrop
    }
}
