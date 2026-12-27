extension Raster.Fill {
    @usableFromInline
    internal struct Cell {
        @usableFromInline
        internal var area: Scalar = 0
        @usableFromInline
        internal var cover: Scalar = 0
        @usableFromInline
        internal var full = 0
        @usableFromInline
        internal var touched = false

        @inlinable
        internal init() {}
    }
}
