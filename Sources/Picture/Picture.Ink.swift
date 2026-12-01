extension Picture {
    /// How a run of text is set and painted: a parsed font, a size in pixels (an em), a colour, and its
    /// tracking, the extra advance after every glyph as a share of the size, 0 by default.
    public struct Ink: Sendable {
        public var font: ISO.`14496`.`22`.FontFile

        public var size: Double

        public var color: Picture.Color

        public var tracking: Double

        public init(font: ISO.`14496`.`22`.FontFile, size: Double, color: Picture.Color, tracking: Double = 0) {
            self.font = font
            self.size = size
            self.color = color
            self.tracking = tracking
        }
    }
}

extension Picture.Ink {
    /// A string set in this ink's font at its size, or at another, and at its tracking: `Typesetting.Text` of
    /// them, with the figures given, proportional by default.
    public func text(
        _ string: Swift.String,
        size: Double? = nil,
        figures: Typesetting.Figures = .proportional
    ) throws(Typesetting.Error) -> Typesetting.Text {
        try Typesetting.Text(string, font: font, size: size ?? self.size, tracking: tracking, figures: figures)
    }
}

extension Picture.Ink {
    /// The width of a cell of a grid of type in this ink: its font's pitch at its size when the font is fixed
    /// pitch, and otherwise the advance of its capital M.
    public var cell: Double {
        get throws(Typesetting.Error) {
            let metrics = try Typesetting.Metrics(font: font, size: size)
            if let pitch = metrics.pitch { return pitch }
            return try text("M").glyphs.first?.advance ?? metrics.figure
        }
    }
}
