extension Raster {
    @frozen public struct Kernel<Scalar: BinaryFloatingPoint> {
        public let weights: [Scalar]

        @inlinable
        public init(weights: [Scalar]) throws(Error) {
            guard !weights.isEmpty else { throw .empty }
            guard weights.count % 2 == 1 else { throw .even }
            guard weights.allSatisfy({ $0.isFinite && $0 >= 0 }) else { throw .weight }
            let total = weights.reduce(0, +)
            guard total > 0, total.isFinite else { throw .zero }
            self.weights = total == 1 ? weights : weights.map { $0 / total }
        }
    }
}

extension Raster.Kernel: Equatable {}
extension Raster.Kernel: Hashable {}
extension Raster.Kernel: Sendable where Scalar: Sendable {}

extension Raster.Kernel {
    @inlinable
    public static var identity: Self { Self(normalized: [1]) }

    @inlinable
    public var radius: Cardinal { Cardinal((weights.count / 2).magnitude) }

    @inlinable
    public static func box(radius: Cardinal) throws(Error) -> Self {
        let count = try taps(radius)
        return Self(normalized: [Scalar](repeating: 1 / Scalar(count), count: Swift.max(count, 1)))
    }

    @inlinable
    internal static func taps(_ radius: Cardinal) throws(Error) -> Int {
        guard let reach = Int(exactly: radius), case (let sides, false) = reach.multipliedReportingOverflow(by: 2) else { throw .radius }
        return sides &+ 1
    }

    @inlinable
    internal init(normalized weights: [Scalar]) { self.weights = weights }

    @inlinable
    internal var chain: Raster.Chain<Scalar> { Raster.Chain(first: 0 &- weights.count / 2, weights: weights) }
}

extension Raster.Kernel where Scalar: Exponential.`Protocol` {
    @inlinable
    public static func gaussian(deviation: Scalar, radius: Cardinal? = nil) throws(Error) -> Self {
        guard deviation.isFinite, deviation >= 0 else { throw .weight }
        guard deviation > 0 else { return .identity }
        let count = try taps(radius ?? Cardinal(Raster.whole(deviation * Scalar(3), .up, from: 0, to: .max).magnitude))
        var weights = stride(from: 0, to: count, by: 1).map { index in
            let distance = Scalar(index &- count / 2) / deviation
            return Scalar.exp(-distance * distance / 2)
        }
        let total = weights.reduce(0, +)
        for index in weights.indices { weights[index] /= total }
        return Self(normalized: weights)
    }
}
