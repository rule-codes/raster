extension Raster.Kernel {
    @frozen public enum Error: Swift::Error, Equatable {
        case empty
        case even
        case weight
        case zero
        case radius
    }
}
