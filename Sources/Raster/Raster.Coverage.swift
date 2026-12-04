extension Raster {
    /// Whether a point of a raster lies inside an outline.
    public enum Coverage: Sendable, Hashable {
        /// The point lies inside.
        case covered
        /// The point lies outside.
        case uncovered
    }
}
