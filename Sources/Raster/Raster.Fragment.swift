extension Raster {
    @usableFromInline
    internal struct Fragment<Scalar: BinaryFloatingPoint> {
        @usableFromInline
        internal let triangle: Int
        @usableFromInline
        internal let depth: Scalar

        @inlinable
        internal init(triangle: Int = -1, depth: Scalar = 0) {
            self.triangle = triangle
            self.depth = depth
        }
    }
}

extension Raster.Fragment {
    @inlinable
    internal var isFound: Bool { triangle >= 0 }
}
