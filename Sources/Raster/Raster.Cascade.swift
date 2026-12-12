extension Raster {
    @frozen public struct Cascade<Scalar: BinaryFloatingPoint> {
        public let count: Cardinal
        public let radius: Cardinal
        public let end: Scalar

        @inlinable
        public init(count: Cardinal, radius: Cardinal, end: Scalar) throws(Kernel<Scalar>.Error) {
            guard end.isFinite, end >= 0, end <= 1 else { throw .weight }
            self.count = count
            self.radius = radius
            self.end = end
        }
    }
}

extension Raster.Cascade: Equatable {}
extension Raster.Cascade: Hashable {}
extension Raster.Cascade: Sendable where Scalar: Sendable {}

extension Raster.Cascade {
    @inlinable
    public static var identity: Self { Self(passes: .zero, radius: .zero, end: 0) }

    @inlinable
    public static func gaussian(deviation: Scalar, count: Cardinal = 5) throws(Raster.Kernel<Scalar>.Error) -> Self {
        let passes = Int(bitPattern: count)
        guard deviation.isFinite, deviation >= 0, passes > 0 else { throw .weight }
        guard deviation > 0 else { return .identity }
        let share = deviation * deviation / Scalar(passes)
        let radius = Int(((12 * share + 1).squareRoot() / 2 - Scalar(1) / 2).rounded(.down))
        let reach = Scalar(radius + 1)
        let inner = Scalar(radius) * reach * Scalar(2 * radius + 1) / 3
        let end = (share * Scalar(2 * radius + 1) - inner) / (2 * reach * reach - 2 * share)
        return try Self(count: count, radius: Cardinal(UInt(radius)), end: Swift.min(Swift.max(end, 0), 1))
    }

    @inlinable
    public var reach: Cardinal { Cardinal(UInt(passes * (width + 1))) }

    @inlinable
    internal var passes: Int { Int(bitPattern: count) }

    @inlinable
    internal var width: Int { Int(bitPattern: radius) }

    @inlinable
    public var variance: Scalar {
        let reach = Scalar(width + 1)
        let inner = Scalar(width) * reach * Scalar(2 * width + 1) / 3
        return Scalar(passes) * (inner + 2 * end * reach * reach) / (Scalar(2 * width + 1) + 2 * end)
    }

    @inlinable
    public var kernel: Raster.Kernel<Scalar> {
        let span = 2 * width + 3
        let total = Scalar(2 * width + 1) + 2 * end
        let inner = 1 / total
        let outer = end / total
        var weights = [Scalar](repeating: 0, count: 1 + passes * (span - 1))
        weights[0] = 1
        var length = 1
        var pass = 0
        while pass < passes {
            let next = length + span - 1
            var k = next - 1
            while k >= 0 {
                var sum: Scalar = 0
                var j = Swift.min(k, span - 1)
                while j >= 0, k - j < length {
                    sum += weights[k - j] * (j == 0 || j == span - 1 ? outer : inner)
                    j -= 1
                }
                weights[k] = sum
                k -= 1
            }
            length = next
            pass += 1
        }
        return Raster.Kernel(normalized: weights)
    }

    @inlinable
    internal init(passes: Cardinal, radius: Cardinal, end: Scalar) {
        self.count = passes
        self.radius = radius
        self.end = end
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
    internal func smoothed(_ cascade: Cascade<Pixel.Scalar>, down: Bool, edge: Edge) -> Self {
        guard cascade.passes > 0 else { return self }
        let reach = Int(bitPattern: cascade.reach)
        let radius = cascade.width
        let end = cascade.end
        let scale = Pixel.Scalar(1) / (Pixel.Scalar(2 * radius + 1) + 2 * end)
        let lines = down ? columns : rows
        let length = down ? rows : columns
        let along = down ? columns : 1
        let apart = down ? 1 : columns
        let passes = cascade.passes
        var first = [Pixel](repeating: .zero, count: length + 2 * reach)
        var second = first
        let result = unsafe [Pixel](unsafeUninitializedCapacity: storage.count) { output, initialized in
            storage.withUnsafeBufferPointer { pixels in
                first.withUnsafeMutableBufferPointer { first in
                    second.withUnsafeMutableBufferPointer { second in
                        var line = unsafe first
                        var next = unsafe second
                        var index = 0
                        while index < lines {
                            let start = index &* apart
                            var position = 0
                            while position < reach {
                                let at = position - reach
                                unsafe line[position] = down ? self[column: index, row: at, edge: edge] : self[column: at, row: index, edge: edge]
                                position += 1
                            }
                            while position < reach + length {
                                unsafe line[position] = unsafe pixels[start &+ (position &- reach) &* along]
                                position += 1
                            }
                            while position < line.count {
                                let at = position - reach
                                unsafe line[position] = down ? self[column: index, row: at, edge: edge] : self[column: at, row: index, edge: edge]
                                position += 1
                            }
                            var count = line.count
                            var pass = 0
                            while pass < passes {
                                let kept = count - 2 * (radius + 1)
                                var sum = Pixel.zero
                                var tap = 1
                                while tap <= 2 * radius + 1 {
                                    sum += unsafe line[tap]
                                    tap += 1
                                }
                                var at = 0
                                while at < kept {
                                    let centre = at + radius + 1
                                    unsafe next[at] = unsafe (sum + end * (line[centre - radius - 1] + line[centre + radius + 1])) * scale
                                    if at + 1 < kept {
                                        sum += unsafe line[centre + radius + 1] - line[centre - radius]
                                    }
                                    at += 1
                                }
                                unsafe swap(&line, &next)
                                count = kept
                                pass += 1
                            }
                            position = 0
                            while position < length {
                                unsafe (output.baseAddress.unsafelyUnwrapped + (start &+ position &* along)).initialize(to: line[position])
                                position += 1
                            }
                            index += 1
                        }
                    }
                }
            }
            initialized = storage.count
        }
        return Self(width: width, height: height, valid: result)
    }
}
