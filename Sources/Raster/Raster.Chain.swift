extension Raster {
    @usableFromInline
    internal struct Chain<Scalar: BinaryFloatingPoint> {
        @usableFromInline
        internal var first: Int
        @usableFromInline
        internal var rest: [(offset: Int, parameter: Scalar)] = []

        @inlinable
        internal init(first start: Int, rest: [(offset: Int, parameter: Scalar)]) {
            self.first = start
            self.rest = rest
        }

        @inlinable
        internal init(first start: Int, weights: [Scalar]) {
            first = start &+ weights.count / 2
            rest.reserveCapacity(weights.count &- 1)
            var total: Scalar = 0
            for (index, weight) in weights.enumerated() where weight > 0 {
                if total > 0 {
                    total += weight
                    rest.append((start &+ index, weight / total))
                } else {
                    total = weight
                    first = start &+ index
                }
            }
        }
    }
}

extension Raster.Chain {
    @inlinable
    internal var last: Int { rest.last?.offset ?? first }

    @inlinable
    internal func value<Failure: Swift::Error>(
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel,
        pixel: (Int) -> Pixel
    ) throws(Failure) -> Pixel {
        var result = pixel(first)
        for tap in rest { result = try mix(result, pixel(tap.offset), tap.parameter) }
        return result
    }
}
