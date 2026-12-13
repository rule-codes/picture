import Matrix

extension Painter {
    package struct Part {
        let coverage: Painter.Coverage
        let sheet: Painter.Sheet
        let map: Matrix<2, 3, Float>
    }
}

extension Painter.Part {
    @inline(always)
    func source(_ x: Int32, _ y: Int32) -> Painter.Pixel {
        let read = map.centre(x, y)
        return sheet.sample(read[0] + Float(sheet.box.left), read[1] + Float(sheet.box.top))
    }

    @inline(always)
    func put(over backdrop: Painter.Pixel, _ x: Int32, _ y: Int32) -> Painter.Pixel {
        let covered = coverage[x, y]
        return covered > 0 ? source(x, y).composited(over: backdrop, coverage: covered).stored : backdrop
    }
}
