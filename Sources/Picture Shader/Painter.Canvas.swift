extension Painter {
    /// What a kernel draws on, limited to a clip's shares where there is one.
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
    /// Puts in place of a pixel what `change` makes of it, by the clip's share.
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

    /// The clip's share of a pixel; one without a clip.
    @inline(always)
    func share(_ x: Int32, _ y: Int32) -> Float {
        clipped ? clip[x, y] : 1
    }

    /// Puts a layer's pixel down as its composite says.
    @inline(always)
    func put(_ pixel: Painter.Pixel, _ x: Int32, _ y: Int32, _ mode: Painter.Mode) {
        update(x, y) { mode.put(pixel, over: $0) }
    }
}
