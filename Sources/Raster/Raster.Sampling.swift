extension Raster {
    @frozen public enum Sampling: Hashable, Sendable {
        case nearest
        case bilinear
    }
}
