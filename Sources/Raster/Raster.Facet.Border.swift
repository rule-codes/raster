extension Raster.Facet {
    @usableFromInline
    internal struct Border {
        @usableFromInline
        internal let anchor: (x: Scalar, y: Scalar)
        @usableFromInline
        internal let run: (x: Scalar, y: Scalar)
        @usableFromInline
        internal let reversed: Bool
        @usableFromInline
        internal let owns: Bool

        @inlinable
        internal init(from start: (x: Scalar, y: Scalar), to end: (x: Scalar, y: Scalar)) {
            reversed = end.y < start.y || (end.y == start.y && end.x < start.x)
            anchor = reversed ? end : start
            run = reversed ? (start.x - end.x, start.y - end.y) : (end.x - start.x, end.y - start.y)
            let along = (x: end.x - start.x, y: end.y - start.y)
            owns = along.y < 0 || (along.y == 0 && along.x > 0)
        }
    }
}

extension Raster.Facet.Border {
    @inlinable
    internal func side(x: Scalar, y: Scalar) -> Scalar {
        side(x: x, level: level(y: y))
    }

    @inlinable
    @inline(__always)
    internal func level(y: Scalar) -> Scalar {
        run.x * (y - anchor.y)
    }

    @inlinable
    @inline(__always)
    internal func side(x: Scalar, level: Scalar) -> Scalar {
        let measure = level - run.y * (x - anchor.x)
        return reversed ? -measure : measure
    }

    @inlinable
    internal func admits(x: Scalar, y: Scalar) -> Bool {
        let side = side(x: x, y: y)
        return side > 0 || (side == 0 && owns)
    }
}
