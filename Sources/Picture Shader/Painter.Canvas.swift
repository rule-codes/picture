extension Painter {
    package struct Canvas {
        let sheet: Painter.Sheet
        let clip: Painter.Coverage
        let clipped: Bool

        @inline(always)
        init(_ sheet: Painter.Sheet, clip: Painter.Coverage, _ clipped: Bool) {
            self.sheet = sheet
            self.clip = clip
            self.clipped = clipped
        }
    }
}

extension Painter.Canvas {
    @inline(always)
    func update(_ x: Int32, _ y: Int32, _ change: (Painter.Pixel) -> Painter.Pixel) {
        let old = sheet[within: x, y]
        let pixel = change(old)
        guard clipped else {
            sheet[within: x, y] = pixel
            return
        }
        let share = clip[x, y]
        sheet[within: x, y] = share == 1 ? pixel : old.interpolated(to: pixel, at: share)
    }

    @inline(always)
    func share(_ x: Int32, _ y: Int32) -> Float {
        clipped ? clip[x, y] : 1
    }

    @inline(always)
    func put(_ pixel: Painter.Pixel, _ x: Int32, _ y: Int32, _ mode: Painter.Mode) {
        update(x, y) { mode.put(pixel, over: $0) }
    }
}
