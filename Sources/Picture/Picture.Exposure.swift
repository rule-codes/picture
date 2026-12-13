public import Raster

extension Picture {
    public enum Exposure: Sendable, Hashable {
        case samples(Cardinal)

        case bands(Cardinal)
    }
}
