extension Picture.Reading {
    struct Letter: Sendable {
        var scalar: Unicode.Scalar
        var contours: [Contour]
        var advance: Double
    }
}
