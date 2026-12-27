extension Raster {
    @frozen public struct Cascade<Scalar: BinaryFloatingPoint> {
        @usableFromInline
        internal let passes: Int
        @usableFromInline
        internal let width: Int
        public let end: Scalar

        @inlinable
        public init(count: Cardinal, radius: Cardinal, end: Scalar) throws(Kernel<Scalar>.Error) {
            guard end.isFinite, end >= 0, end <= 1 else { throw .weight }
            let limit = Int.max / 8
            guard let passes = Int(exactly: count), let width = Int(exactly: radius), width <= limit,
                case (let inner, false) = passes.multipliedReportingOverflow(by: width),
                case (let reach, false) = inner.addingReportingOverflow(passes), reach <= limit
            else { throw .radius }
            self.passes = passes
            self.width = width
            self.end = end
        }

        @inlinable
        internal init() {
            self.passes = 0
            self.width = 0
            self.end = 0
        }
    }
}

extension Raster.Cascade: Equatable {}
extension Raster.Cascade: Hashable {}
extension Raster.Cascade: Sendable where Scalar: Sendable {}

extension Raster.Cascade {
    @inlinable
    public static var identity: Self { Self() }

    @inlinable
    public var count: Cardinal { Cardinal(passes.magnitude) }

    @inlinable
    public var radius: Cardinal { Cardinal(width.magnitude) }

    @inlinable
    public static func gaussian(deviation: Scalar, count: Cardinal = 5) throws(Raster.Kernel<Scalar>.Error) -> Self {
        let passes = Int(clamping: count)
        guard deviation.isFinite, deviation >= 0, passes > 0 else { throw .weight }
        guard deviation > 0 else { return .identity }
        let share = deviation * deviation / Scalar(passes)
        let limit = Int.max / 8
        let radius = Raster.whole((share * Scalar(12) + Scalar(1)).squareRoot() / 2 - Scalar(1) / 2, .down, from: 0, to: limit)
        guard radius < limit else { throw .radius }
        let reach = Scalar(radius &+ 1)
        let taps = Scalar(2 &* radius &+ 1)
        let inner = Scalar(radius) * reach * taps / 3
        let end = (share * taps - inner) / ((reach * reach - share) * Scalar(2))
        return try Self(count: count, radius: Cardinal(radius.magnitude), end: Swift.min(Swift.max(end, 0), 1))
    }

    @inlinable
    public var reach: Cardinal { Cardinal(spread.magnitude) }

    @inlinable
    internal var spread: Int { passes &* (width &+ 1) }

    @inlinable
    internal var total: Scalar { Scalar(2 &* width &+ 1) + end + end }

    @inlinable
    public var variance: Scalar {
        let reach = Scalar(width &+ 1)
        let inner = Scalar(width) * reach * Scalar(2 &* width &+ 1) / 3
        return Scalar(passes) * (inner + (end + end) * reach * reach) / total
    }

    @inlinable
    public var kernel: Raster.Kernel<Scalar> {
        let last = 2 &* width &+ 2
        let inner = 1 / total
        let outer = end / total
        var weights = [Scalar](repeating: 0, count: Swift.max(2 &* spread &+ 1, 1))
        weights[0] = 1
        for pass in 0..<passes {
            let length = pass &* last
            for place in stride(from: length &+ last, through: 0, by: -1) {
                var sum: Scalar = 0
                for tap in stride(from: Swift.min(place, last), through: Swift.max(place &- length, 0), by: -1) {
                    sum += weights[place &- tap] * (tap == 0 || tap == last ? outer : inner)
                }
                weights[place] = sum
            }
        }
        return Raster.Kernel(normalized: weights)
    }
}

extension Raster where Pixel: SIMD, Pixel.Scalar: BinaryFloatingPoint {
    @inlinable
    public func smoothed(
        horizontal: Cascade<Pixel.Scalar>,
        vertical: Cascade<Pixel.Scalar>,
        edge: Edge
    ) -> Self {
        guard !isEmpty else { return self }
        return smoothed(horizontal, down: false, edge: edge).smoothed(vertical, down: true, edge: edge)
    }

    @inlinable
    @inline(__always)
    internal static func read(_ line: UnsafeMutableBufferPointer<Pixel>, _ position: Int) -> Pixel { unsafe line[position] }

    @inlinable
    @inline(__always)
    internal static func write(_ pixel: Pixel, _ line: UnsafeMutableBufferPointer<Pixel>, _ position: Int) { unsafe line[position] = pixel }

    @inlinable
    internal func smoothed(_ cascade: Cascade<Pixel.Scalar>, down: Bool, edge: Edge) -> Self {
        guard cascade.passes > 0 else { return self }
        let reach = cascade.spread
        let span = 2 &* cascade.width &+ 2
        let end = cascade.end
        let scale = 1 / cascade.total
        let lines = down ? columns : rows
        let length = down ? rows : columns
        var first = [Pixel](repeating: .zero, count: Swift.max(length &+ 2 &* reach, 0))
        var second = first
        var result = self
        first.withUnsafeMutableBufferPointer { first in
            second.withUnsafeMutableBufferPointer { second in
                var line = unsafe first
                var next = unsafe second
                for index in stride(from: 0, to: lines, by: 1) {
                    for position in line.indices {
                        let at = position &- reach
                        unsafe Self.write(down ? self[column: index, row: at, edge: edge] : self[column: at, row: index, edge: edge], line, position)
                    }
                    var count = line.count
                    for _ in 0..<cascade.passes {
                        count &-= span
                        var sum = Pixel.zero
                        for tap in stride(from: 1, to: span, by: 1) { sum += unsafe Self.read(line, tap) }
                        for at in stride(from: 0, to: count, by: 1) {
                            let (leaving, entering) = unsafe (Self.read(line, at), Self.read(line, at &+ span))
                            unsafe Self.write((sum + end * (leaving + entering)) * scale, next, at)
                            sum += entering - (unsafe Self.read(line, at &+ 1))
                        }
                        unsafe swap(&line, &next)
                    }
                    for position in stride(from: 0, to: length, by: 1) {
                        let pixel = unsafe Self.read(line, position)
                        if down { result[column: index, row: position] = pixel } else { result[column: position, row: index] = pixel }
                    }
                }
            }
        }
        return result
    }
}
