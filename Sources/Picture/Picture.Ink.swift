extension Picture {
    public struct Ink: Hashable, Sendable {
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
    public func text(
        _ string: Swift.String,
        size: Double? = nil,
        figures: Typesetting.Figures = .proportional
    ) throws(Typesetting.Error) -> Typesetting.Text {
        try Typesetting.Text(string, font: font, size: size ?? self.size, tracking: tracking, figures: figures)
    }
}

extension Picture.Ink {
    public var cell: Double {
        get throws(Typesetting.Error) {
            let metrics = try Typesetting.Metrics(font: font, size: size)
            if let pitch = metrics.pitch { return pitch }
            guard let capital = try text("M").glyphs.first else { return metrics.figure }
            return capital.advance
        }
    }
}
