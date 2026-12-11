extension Raster {
    @frozen public struct Facet<Scalar: BinaryFloatingPoint> {
        @usableFromInline
        internal let edges: InlineArray<3, Border>
        @usableFromInline
        internal let depths: InlineArray<3, Scalar>
        @usableFromInline
        internal let exchanged: Bool
        @usableFromInline
        internal let floor: Scalar
        @usableFromInline
        internal let low: (x: Scalar, y: Scalar)
        @usableFromInline
        internal let high: (x: Scalar, y: Scalar)

        @inlinable
        public init?(_ triangle: InlineArray<3, Point<3, Scalar>>) {
            let first = triangle[0]
            var second = triangle[1]
            var third = triangle[2]
            guard
                triangle.indices.allSatisfy({ index in
                    triangle[index].x.isFinite && triangle[index].y.isFinite && triangle[index].z.isFinite
                })
            else { return nil }
            let turn = (second.x - first.x) * (third.y - first.y) - (second.y - first.y) * (third.x - first.x)
            guard turn > 0 || turn < 0 else { return nil }
            exchanged = turn < 0
            if exchanged { swap(&second, &third) }
            edges = [
                Border(from: (second.x, second.y), to: (third.x, third.y)),
                Border(from: (third.x, third.y), to: (first.x, first.y)),
                Border(from: (first.x, first.y), to: (second.x, second.y)),
            ]
            depths = [first.z, second.z, third.z]
            let spread = first.z.magnitude + second.z.magnitude + third.z.magnitude
            floor = Swift.min(first.z, second.z, third.z) - 16 * Scalar.ulpOfOne * spread
            low = (Swift.min(first.x, second.x, third.x), Swift.min(first.y, second.y, third.y))
            high = (Swift.max(first.x, second.x, third.x), Swift.max(first.y, second.y, third.y))
        }
    }
}

extension Raster.Facet {
    @inlinable
    public func sample(x: Scalar, y: Scalar) -> (weights: InlineArray<3, Scalar>, depth: Scalar)? {
        sample(x: x, levels: levels(y: y))
    }

    @inlinable
    @inline(__always)
    internal func levels(y: Scalar) -> InlineArray<3, Scalar> {
        [edges[0].level(y: y), edges[1].level(y: y), edges[2].level(y: y)]
    }

    @inlinable
    @inline(__always)
    internal func sample(x: Scalar, levels: InlineArray<3, Scalar>) -> (weights: InlineArray<3, Scalar>, depth: Scalar)? {
        let first = edges[0].side(x: x, level: levels[0])
        guard first > 0 || (first == 0 && edges[0].owns) else { return nil }
        let second = edges[1].side(x: x, level: levels[1])
        guard second > 0 || (second == 0 && edges[1].owns) else { return nil }
        let third = edges[2].side(x: x, level: levels[2])
        guard third > 0 || (third == 0 && edges[2].owns) else { return nil }
        let sum = first + second + third
        guard sum > 0 else { return nil }
        let one = first / sum
        let two = second / sum
        let three = third / sum
        let depth = one * depths[0] + two * depths[1] + three * depths[2]
        return (exchanged ? [one, three, two] : [one, two, three], depth)
    }
}

extension Raster.Facet {
    @inlinable
    internal func span(y: Scalar, from first: Int, to end: Int) -> (first: Int, end: Int) {
        let half: Scalar = 1 / 2
        var low = first
        var high = end
        var edge = 0
        while edge < 3, low < high {
            let border = edges[edge]
            edge += 1
            guard border.run.y > 0 || border.run.y < 0 else {
                guard border.admits(x: Raster.real(low) + half, y: y) else { return (first, first) }
                continue
            }
            let level = border.run.x * (y - border.anchor.y)
            guard level.isFinite, border.run.y.isFinite else { continue }
            let crossing = border.anchor.x + level / border.run.y - half
            if border.reversed == (border.run.y > 0) {
                let column = Raster.whole(crossing, .down, from: low, to: high) - 1
                if column > low, !border.admits(x: Raster.real(column - 1) + half, y: y) { low = column }
            } else {
                let column = Raster.whole(crossing, .up, from: low, to: high) + 2
                if column < high, !border.admits(x: Raster.real(column) + half, y: y) { high = column }
            }
        }
        return low < high ? (low, high) : (first, first)
    }
}

extension Raster.Facet {
    @inlinable
    @inline(__always)
    public static func shares(_ weights: InlineArray<3, Scalar>, over divisors: InlineArray<3, Scalar>) -> InlineArray<3, Scalar>? {
        let a = weights[0] / divisors[0]
        let b = weights[1] / divisors[1]
        let c = weights[2] / divisors[2]
        let total = a + b + c
        guard total != 0, total.isFinite else { return nil }
        return [a / total, b / total, c / total]
    }
}
