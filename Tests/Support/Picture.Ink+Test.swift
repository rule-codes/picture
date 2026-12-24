public import Picture

extension Picture.Ink {
    public init(_ font: ISO.`14496`.`22`.FontFile, _ size: Double, _ color: Picture.Color = .white) {
        self.init(font: font, size: size, color: color)
    }
}
