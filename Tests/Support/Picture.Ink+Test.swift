public import Picture

extension Picture.Ink {
    /// An ink of a font at a size, white unless a colour is given, untracked: `init(font:size:color:tracking:)`
    /// written short for the many inks a test of a component sets.
    public init(_ font: ISO.`14496`.`22`.FontFile, _ size: Double, _ color: Picture.Color = .white) {
        self.init(font: font, size: size, color: color)
    }
}
