extension Raster {
    @frozen public enum Sampling: Hashable {
        case nearest
        case bilinear
    }
}
