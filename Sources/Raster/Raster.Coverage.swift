extension Raster {
    @frozen public enum Coverage: Sendable, Hashable {
        case covered
        case uncovered
    }
}
