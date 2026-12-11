extension Raster {
    @frozen public enum Error: Swift::Error, Equatable, Sendable {
        case count
        case bounds
    }
}
