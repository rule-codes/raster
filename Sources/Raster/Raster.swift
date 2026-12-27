public import Direction
public import Geometry
public import Numeric

@frozen public struct Raster<Pixel> {
    @usableFromInline
    internal let extent: Extent
    @usableFromInline
    internal var storage: [Pixel]

    @inlinable
    public init(width: Cardinal, height: Cardinal, pixels: [Pixel]) throws(Error) {
        guard let extent = Extent(width, height), pixels.count == extent.count else { throw .count }
        self.extent = extent
        self.storage = pixels
    }
}

extension Raster: Equatable where Pixel: Equatable {}
extension Raster: Hashable where Pixel: Hashable {}
extension Raster: Sendable where Pixel: Sendable {}

extension Raster {
    @inlinable
    public static var empty: Self { Self(Extent(), valid: []) }

    @inlinable
    public init(width: Cardinal, height: Cardinal, repeating pixel: Pixel) throws(Error) {
        guard let extent = Extent(width, height) else { throw .count }
        self.init(extent, repeating: pixel)
    }

    @inlinable
    public init?<Failure: Swift::Error>(
        width: Cardinal,
        height: Cardinal,
        _ pixel: (_ x: Ordinal, _ y: Ordinal) throws(Failure) -> Pixel
    ) throws(Failure) {
        guard let extent = Extent(width, height) else { return nil }
        self = try Self.filled(extent) { x, y throws(Failure) in try pixel(Ordinal(x.magnitude), Ordinal(y.magnitude)) }
    }

    @inlinable
    public var width: Cardinal { Cardinal(columns.magnitude) }

    @inlinable
    public var height: Cardinal { Cardinal(rows.magnitude) }

    @inlinable
    public var pixels: [Pixel] { storage }

    @inlinable
    public var isEmpty: Bool { storage.isEmpty }

    @inlinable
    public subscript(x x: Ordinal, y y: Ordinal) -> Pixel? {
        guard x < Ordinal(width), y < Ordinal(height) else { return nil }
        return self[column: Int(bitPattern: x), row: Int(bitPattern: y)]
    }

    @inlinable
    public mutating func replace(x: Ordinal, y: Ordinal, with pixel: Pixel) throws(Error) {
        guard x < Ordinal(width), y < Ordinal(height) else { throw .bounds }
        self[column: Int(bitPattern: x), row: Int(bitPattern: y)] = pixel
    }

    @inlinable
    public func row(_ y: Ordinal) -> ArraySlice<Pixel>? {
        guard y < Ordinal(height) else { return nil }
        return storage.dropFirst(Swift.max(Int(bitPattern: y) &* columns, 0)).prefix(columns)
    }
}

extension Raster {
    @inlinable
    public func cropped(to region: Region) throws(Error) -> Self {
        guard let left = Int(exactly: region.x), let top = Int(exactly: region.y),
            let extent = Extent(region.width, region.height),
            holds(extent, left: left, top: top)
        else { throw .bounds }
        return Self.filled(extent) { x, y in self[column: left &+ x, row: top &+ y] }
    }

    @inlinable
    public func replacing(x: Ordinal, y: Ordinal, with other: Self) throws(Error) -> Self {
        guard let left = Int(exactly: x), let top = Int(exactly: y), holds(other.extent, left: left, top: top) else { throw .bounds }
        var result = self
        result.place(other, left: left, top: top)
        return result
    }

    @inlinable
    internal func holds(_ other: Extent, left: Int, top: Int) -> Bool {
        left >= 0 && top >= 0 && other.columns <= columns - left && other.rows <= rows - top
    }

    @inlinable
    internal mutating func place(_ other: Self, left: Int, top: Int) {
        for row in 0..<other.rows {
            for column in 0..<other.columns {
                self[column: left &+ column, row: top &+ row] = other[column: column, row: row]
            }
        }
    }
}

extension Raster {
    @inlinable
    public init(tiling tiles: [Self], columns: Cardinal, gap: Cardinal = .zero, fill: Pixel) throws(Error) {
        guard !tiles.isEmpty else {
            self = .empty
            return
        }
        let limit = Int(clamping: columns)
        guard limit > 0, let space = Int(exactly: gap) else { throw .count }
        let across = Swift.min(limit, tiles.count)
        var widths = [Int](repeating: 0, count: across)
        var heights: [Int] = []
        heights.reserveCapacity(tiles.count / across + 1)
        var rest = tiles[...]
        while !rest.isEmpty {
            var tall = 0
            for index in widths.indices {
                guard let tile = rest.popFirst() else { break }
                widths[index] = Swift.max(widths[index], tile.columns)
                tall = Swift.max(tall, tile.rows)
            }
            heights.append(tall)
        }
        guard let wide = Self.start(&widths, gap: space), let tall = Self.start(&heights, gap: space),
            let extent = Extent(Cardinal(wide.magnitude), Cardinal(tall.magnitude))
        else { throw .count }
        self.init(extent, repeating: fill)
        rest = tiles[...]
        for top in heights {
            for (left, tile) in Swift.zip(widths, rest) { place(tile, left: left, top: top) }
            rest = rest.dropFirst(across)
        }
    }

    @inlinable
    internal static func start(_ lengths: inout [Int], gap: Int) -> Int? {
        var end = 0
        for index in lengths.indices {
            if index > lengths.startIndex {
                let (spaced, far) = end.addingReportingOverflow(gap)
                guard !far else { return nil }
                end = spaced
            }
            let length = lengths[index]
            lengths[index] = end
            let (next, far) = end.addingReportingOverflow(length)
            guard !far else { return nil }
            end = next
        }
        return end
    }
}

extension Raster {
    @inlinable
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Pixel) throws(Failure) -> Result
    ) throws(Failure) -> Raster<Result> {
        var result: [Result] = []
        result.reserveCapacity(pixels.count)
        for pixel in pixels { result.append(try transform(pixel)) }
        return Raster<Result>(extent, valid: result)
    }

    @inlinable
    public func zip<Other, Result, Failure: Swift::Error>(
        _ other: Raster<Other>,
        _ combine: (Pixel, Other) throws(Failure) -> Result
    ) throws(Failure) -> Raster<Result>? {
        guard extent == other.extent else { return nil }
        var result: [Result] = []
        result.reserveCapacity(pixels.count)
        for (first, second) in Swift.zip(storage, other.storage) { result.append(try combine(first, second)) }
        return Raster<Result>(extent, valid: result)
    }

    @inlinable
    public func reduce<Result, Failure: Swift::Error>(
        _ initial: Result,
        _ next: (Result, Pixel) throws(Failure) -> Result
    ) throws(Failure) -> Result {
        var result = initial
        for pixel in pixels { result = try next(result, pixel) }
        return result
    }

    @inlinable
    public func reduce<Result, Failure: Swift::Error>(
        into initial: Result,
        _ update: (inout Result, Pixel) throws(Failure) -> Void
    ) throws(Failure) -> Result {
        var result = initial
        for pixel in pixels { try update(&result, pixel) }
        return result
    }
}

extension Raster {
    @inlinable
    public func sample<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        at point: Point<2, Scalar>,
        _ sampling: Sampling,
        edge: Edge,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Pixel? {
        guard point.x.isFinite, point.y.isFinite, !isEmpty || edge.isConstant else { return nil }
        switch sampling {
        case .nearest:
            return self[column: Self.floor(point.x), row: Self.floor(point.y), edge: edge]

        case .bilinear:
            let half: Scalar = 1 / 2
            return try Self.bilinear(
                across: point.x - half,
                down: point.y - half,
                value: { column, row throws(Failure) in
                    self[column: column, row: row, edge: edge]
                },
                mixing: mix
            )
        }
    }

    @inlinable
    @inline(__always)
    public static func bilinear<Scalar: BinaryFloatingPoint, Value, Failure: Swift::Error>(
        across: Scalar,
        down: Scalar,
        value: (_ column: Int, _ row: Int) throws(Failure) -> Value,
        mixing mix: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let left = across.rounded(.down)
        let top = down.rounded(.down)
        let (column, row) = (lattice(left), lattice(top))
        let right = across - left
        let below = down - top
        let first = try value(column, row)
        let upper = right != 0 ? try mix(first, try value(column &+ 1, row), right) : first
        guard below != 0 else { return upper }
        let next = try value(column, row &+ 1)
        let lower = right != 0 ? try mix(next, try value(column &+ 1, row &+ 1), right) : next
        return try mix(upper, lower, below)
    }

    @inlinable
    public func warped<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        width: Cardinal,
        height: Cardinal,
        _ sampling: Sampling,
        edge: Edge,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel,
        from source: (Point<2, Scalar>) throws(Failure) -> Point<2, Scalar>
    ) throws(Failure) -> Self? {
        guard let extent = Extent(width, height) else { return nil }
        let half: Scalar = 1 / 2
        return try Self.found(extent) { x, y throws(Failure) in
            let point = try source(Point(x: Self.real(x) + half, y: Self.real(y) + half))
            return try self.sample(at: point, sampling, edge: edge, mixing: mix)
        }
    }

    @inlinable
    public func warped<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        by map: Matrix<2, 3, Scalar>,
        width: Cardinal,
        height: Cardinal,
        _ sampling: Sampling,
        edge: Edge,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        let (across, down) = (map.rows[0], map.rows[1])
        return try warped(width: width, height: height, sampling, edge: edge, mixing: mix) { (point: Point<2, Scalar>) throws(Failure) -> Point<2, Scalar> in
            let (x, y) = (point.x, point.y)
            return Point(x: across[0] * x + across[1] * y + across[2], y: down[0] * x + down[1] * y + down[2])
        }
    }
}

extension Raster {
    @inlinable
    public func resampled<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        width: Cardinal,
        height: Cardinal,
        _ filter: Filter,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        guard let extent = Extent(width, height) else { return nil }
        guard extent.count > 0 else { return Self(extent, valid: []) }
        guard !isEmpty, let narrow = Extent(width, self.height) else { return nil }
        let across: [Chain<Scalar>] = filter.chains(from: columns, to: extent.columns)
        let down: [Chain<Scalar>] = filter.chains(from: rows, to: extent.rows)
        let narrowed = try Self.filled(narrow) { x, y throws(Failure) in
            try across[x].value(mixing: mix) { self[column: $0, row: y] }
        }
        return try Self.filled(extent) { x, y throws(Failure) in
            try down[y].value(mixing: mix) { narrowed[column: x, row: $0] }
        }
    }

    @inlinable
    public func convolved<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        horizontal: Kernel<Scalar>,
        vertical: Kernel<Scalar>,
        edge: Edge,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self {
        guard !isEmpty else { return self }
        return try smeared(horizontal.chain, down: false, edge: edge, mixing: mix)
            .smeared(vertical.chain, down: true, edge: edge, mixing: mix)
    }
}

extension Raster {
    @inlinable
    internal var columns: Int { extent.columns }
    @inlinable
    internal var rows: Int { extent.rows }

    @inlinable
    package init(_ extent: Extent, valid pixels: [Pixel]) {
        self.extent = extent
        self.storage = pixels
    }

    @inlinable
    internal init(_ extent: Extent, repeating pixel: Pixel) {
        self.init(extent, valid: [Pixel](repeating: pixel, count: extent.count))
    }

    @inlinable
    internal static func filled<Failure: Swift::Error>(
        _ extent: Extent,
        _ pixel: (_ column: Int, _ row: Int) throws(Failure) -> Pixel
    ) throws(Failure) -> Self {
        let pixels = try unsafe [Pixel](unsafeUninitializedCapacity: extent.count) { output, initialized throws(Failure) in
            for row in 0..<extent.rows {
                for column in 0..<extent.columns {
                    let value = try pixel(column, row)
                    unsafe (output.baseAddress.unsafelyUnwrapped + initialized).initialize(to: value)
                    initialized &+= 1
                }
            }
        }
        return Self(extent, valid: pixels)
    }

    @inlinable
    internal static func found<Failure: Swift::Error>(
        _ extent: Extent,
        _ pixel: (_ column: Int, _ row: Int) throws(Failure) -> Pixel?
    ) throws(Failure) -> Self? {
        var pixels: [Pixel] = []
        pixels.reserveCapacity(extent.count)
        for row in 0..<extent.rows {
            for column in 0..<extent.columns {
                guard let value = try pixel(column, row) else { return nil }
                pixels.append(value)
            }
        }
        return Self(extent, valid: pixels)
    }

    @inlinable
    internal subscript(column column: Int, row row: Int) -> Pixel {
        get { storage[row &* columns &+ column] }
        set { storage[row &* columns &+ column] = newValue }
    }

    @inlinable
    @inline(__always)
    internal subscript(column column: Int, row row: Int, edge edge: Edge) -> Pixel {
        if column >= 0, column < columns, row >= 0, row < rows {
            return storage.withUnsafeBufferPointer { pixels in unsafe pixels[row &* columns &+ column] }
        }
        return outside(column: column, row: row, edge: edge)
    }

    @inlinable
    internal func outside(column: Int, row: Int, edge: Edge) -> Pixel {
        if case .constant(let pixel) = edge { return pixel }
        return self[column: edge.position(column, in: columns), row: edge.position(row, in: rows)]
    }

    @inlinable
    internal func smeared<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        _ chain: Chain<Scalar>,
        down: Bool,
        edge: Edge,
        mixing mix: (Pixel, Pixel, Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self {
        let (first, last) = (chain.first, chain.last)
        guard first != 0 || last != 0 else { return self }
        let step = down ? columns : 1
        let low = 0 &- first
        let high = (down ? rows : columns) &- last
        let start = first &* step
        let rest = chain.rest.map { (stride: $0.offset &* step, parameter: $0.parameter) }
        return try storage.withUnsafeBufferPointer { pixels throws(Failure) -> Self in
            try Self.filled(extent) { x, y throws(Failure) in
                let position = down ? y : x
                if position >= low, position < high {
                    let base = y &* columns &+ x
                    var result = unsafe pixels[base &+ start]
                    for tap in rest { result = try mix(result, unsafe pixels[base &+ tap.stride], tap.parameter) }
                    return result
                }
                return try chain.value(mixing: mix) { offset in
                    down ? self[column: x, row: y &+ offset, edge: edge] : self[column: x &+ offset, row: y, edge: edge]
                }
            }
        }
    }

    @inlinable
    internal static func whole<Scalar: BinaryFloatingPoint>(
        _ value: Scalar,
        _ rule: FloatingPointRoundingRule,
        from lower: Int,
        to upper: Int
    ) -> Int {
        clamped(value.rounded(rule), from: lower, to: upper)
    }

    @inlinable
    @inline(__always)
    internal static func clamped<Scalar: BinaryFloatingPoint>(_ value: Scalar, from lower: Int, to upper: Int) -> Int {
        guard let word = word(value) else { return value > 0 ? upper : lower }
        return Swift.min(Swift.max(word, lower), upper)
    }

    @inlinable
    internal static func origin(_ position: Ordinal) -> Int {
        Swift.min(Int(exactly: position) ?? .max, Int.max / 4)
    }

    @inlinable
    @inline(__always)
    internal static func lattice<Scalar: BinaryFloatingPoint>(_ value: Scalar) -> Int {
        let reach: Scalar = 0x1p30
        return Int(Swift.max(-reach, Swift.min(reach, value)))
    }

    @inlinable
    internal static func floor<Scalar: BinaryFloatingPoint>(_ value: Scalar) -> Int {
        whole(value, .down, from: -0x4000_0000_0000_0000, to: 0x4000_0000_0000_0000)
    }

    @inlinable
    @inline(__always)
    internal static func real<Scalar: BinaryFloatingPoint>(_ value: Int) -> Scalar {
        if let double = Double(value) as? Scalar { return double }
        if let float = Float(value) as? Scalar { return float }
        return Scalar(value)
    }

    @inlinable
    @inline(__always)
    internal static func word<Scalar: BinaryFloatingPoint>(_ value: Scalar) -> Int? {
        if let double = value as? Double { return Int(exactly: double) }
        if let float = value as? Float { return Int(exactly: float) }
        return Int(exactly: value)
    }
}

extension Raster {
    @inlinable
    public func mean<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        against other: Self,
        _ error: (Pixel, Pixel) throws(Failure) -> Scalar
    ) throws(Failure) -> Scalar? {
        guard extent == other.extent, !isEmpty else { return nil }
        var sum: Scalar = 0
        for (first, second) in Swift.zip(storage, other.storage) { sum += try error(first, second) }
        return sum / Scalar(pixels.count)
    }

    @inlinable
    public func means<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        against other: Self,
        tile: Cardinal,
        _ error: (Pixel, Pixel) throws(Failure) -> Scalar
    ) throws(Failure) -> Raster<Scalar>? {
        let side = Int(clamping: tile)
        guard extent == other.extent, !isEmpty, side > 0,
            let tiles = Extent(Cardinal(((columns &- 1) / side &+ 1).magnitude), Cardinal(((rows &- 1) / side &+ 1).magnitude))
        else { return nil }
        var means = Raster<Scalar>(tiles, repeating: 0)
        for row in 0..<rows {
            for column in 0..<columns {
                means[column: column / side, row: row / side] += try error(self[column: column, row: row], other[column: column, row: row])
            }
        }
        for row in 0..<tiles.rows {
            for column in 0..<tiles.columns {
                let wide = Swift.min(side, columns &- column &* side)
                let tall = Swift.min(side, rows &- row &* side)
                means[column: column, row: row] /= Scalar(wide &* tall)
            }
        }
        return means
    }

    @inlinable
    public func psnr<Scalar: BinaryFloatingPoint & Exponential.`Protocol`, Failure: Swift::Error>(
        against other: Self,
        peak: Scalar,
        squared: (Pixel, Pixel) throws(Failure) -> Scalar
    ) throws(Failure) -> Scalar? {
        guard extent == other.extent else { return nil }
        guard let mean = try mean(against: other, squared), mean > 0 else { return .infinity }
        return Scalar.log10(peak * peak / mean) * Scalar(10)
    }
}

extension Raster {
    @inlinable
    public static func fragments<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        of triangles: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>,
        in region: Region,
        empty: Pixel,
        _ pixel: (_ triangle: Ordinal, _ weights: InlineArray<3, Scalar>, _ depth: Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        guard let extent = Extent(region.width, region.height) else { return nil }
        let (facets, nearest) = nearest(of: triangles, in: region, extent)
        let left = origin(region.x)
        let top = origin(region.y)
        let half: Scalar = 1 / 2
        return try filled(extent) { column, row throws(Failure) in
            let fragment = nearest[column: column, row: row]
            guard fragment.isFound, let facet = facets[fragment.triangle],
                let sample = facet.sample(x: real(left &+ column) + half, y: real(top &+ row) + half)
            else { return empty }
            return try pixel(Ordinal(fragment.triangle.magnitude), sample.weights, sample.depth)
        }
    }

    @inlinable
    public static func fragments<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        of triangles: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>,
        in region: Region,
        empty: Pixel,
        _ pixel: (_ triangle: Ordinal, _ depth: Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        guard let extent = Extent(region.width, region.height) else { return nil }
        let (_, nearest) = nearest(of: triangles, in: region, extent)
        return try filled(extent) { column, row throws(Failure) in
            let fragment = nearest[column: column, row: row]
            guard fragment.isFound else { return empty }
            return try pixel(Ordinal(fragment.triangle.magnitude), fragment.depth)
        }
    }

    @inlinable
    internal static func nearest<Scalar: BinaryFloatingPoint>(
        of triangles: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>,
        in region: Region,
        _ extent: Extent
    ) -> (facets: [Facet<Scalar>?], fragments: Raster<Fragment<Scalar>>) {
        let (columns, rows) = (extent.columns, extent.rows)
        let left = origin(region.x)
        let top = origin(region.y)
        let half: Scalar = 1 / 2
        var facets: [Facet<Scalar>?] = []
        var fragments = Raster<Fragment<Scalar>>(extent, repeating: Fragment())
        guard extent.count > 0 else { return (facets, fragments) }
        fragments.storage.withUnsafeMutableBufferPointer { fragments in
            for triangle in triangles {
                let number = facets.count
                let facet = Facet(triangle)
                facets.append(facet)
                guard let facet else { continue }
                let firstColumn = whole(facet.low.x - half, .down, from: left, to: left &+ columns)
                let endColumn = whole(facet.high.x - half, .up, from: left &- 1, to: left &+ columns &- 1) &+ 1
                let firstRow = whole(facet.low.y - half, .down, from: top, to: top &+ rows)
                let endRow = whole(facet.high.y - half, .up, from: top &- 1, to: top &+ rows &- 1) &+ 1
                guard firstColumn < endColumn, firstRow < endRow else { continue }
                let narrow = endColumn &- firstColumn <= 4
                var row = firstRow
                while row < endRow {
                    let base = (row &- top) &* columns &- left
                    let y: Scalar = real(row) + half
                    let span = narrow ? (first: firstColumn, end: endColumn) : facet.span(y: y, from: firstColumn, to: endColumn)
                    let levels = facet.levels(y: y)
                    var column = span.first
                    while column < span.end {
                        let at = base &+ column
                        let kept = unsafe fragments[at]
                        if !kept.isFound || kept.depth >= facet.floor, let sample = facet.sample(x: real(column) + half, levels: levels),
                            !kept.isFound || sample.depth < kept.depth
                        {
                            unsafe fragments[at] = Fragment(triangle: number, depth: sample.depth)
                        }
                        column &+= 1
                    }
                    row &+= 1
                }
            }
        }
        return (facets, fragments)
    }

    @inlinable
    public static func fragments<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        of triangles: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>,
        width: Cardinal,
        height: Cardinal,
        empty: Pixel,
        _ pixel: (_ triangle: Ordinal, _ weights: InlineArray<3, Scalar>, _ depth: Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        try fragments(of: triangles, in: Region(x: .zero, y: .zero, width: width, height: height), empty: empty, pixel)
    }

    @inlinable
    public static func fragments<Scalar: BinaryFloatingPoint, Failure: Swift::Error>(
        of triangles: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>,
        width: Cardinal,
        height: Cardinal,
        empty: Pixel,
        _ pixel: (_ triangle: Ordinal, _ depth: Scalar) throws(Failure) -> Pixel
    ) throws(Failure) -> Self? {
        try fragments(of: triangles, in: Region(x: .zero, y: .zero, width: width, height: height), empty: empty, pixel)
    }
}

extension Raster where Pixel: BinaryFloatingPoint {
    @inlinable
    public static func coverage<Scalar: BinaryFloatingPoint & Numeric.Transcendental, Space>(
        of path: Geometry<Scalar, Space>.Path,
        rule: Direction::Direction.Winding.Rule,
        in region: Region,
        tolerance: Geometry<Scalar, Space>.Length
    ) throws(Geometry<Scalar, Space>.Path.Error) -> Self? {
        let outline = try path.flattened(tolerance: tolerance)
        guard let extent = Extent(region.width, region.height) else { return nil }
        guard extent.count > 0 else { return Self(extent, valid: []) }
        var sides: [Fill<Scalar>.Side] = []
        for subpath in outline.subpaths {
            var corners: [(x: Scalar, y: Scalar)] = [(subpath.start[0], subpath.start[1])]
            for case .line(let line) in subpath.segments {
                corners.append((line.end[0], line.end[1]))
            }
            guard corners.allSatisfy({ $0.x.isFinite && $0.y.isFinite }), var previous = corners.last else { continue }
            for corner in corners {
                if let side = Fill<Scalar>.Side(from: previous, to: corner) { sides.append(side) }
                previous = corner
            }
        }
        return Fill<Scalar>.coverage(
            of: sides,
            rule: rule,
            left: origin(region.x),
            top: origin(region.y),
            extent
        )
    }

    @inlinable
    public static func coverage<Scalar: BinaryFloatingPoint & Numeric.Transcendental, Space>(
        of path: Geometry<Scalar, Space>.Path,
        rule: Direction::Direction.Winding.Rule,
        width: Cardinal,
        height: Cardinal,
        tolerance: Geometry<Scalar, Space>.Length
    ) throws(Geometry<Scalar, Space>.Path.Error) -> Self? {
        try coverage(
            of: path,
            rule: rule,
            in: Region(x: .zero, y: .zero, width: width, height: height),
            tolerance: tolerance
        )
    }
}

extension Raster {
    @inlinable
    @inline(__always)
    public static func steps(
        row: Ordinal,
        rows: Cardinal,
        reach: Cardinal,
        inside: (_ row: Int) -> Bool
    ) -> (within: Int, without: Int) {
        steps(Int(bitPattern: row), of: Int(bitPattern: rows), out: Int(bitPattern: reach), inside: inside)
    }

    @inlinable
    @inline(__always)
    public static func outline<Scalar: BinaryFloatingPoint>(
        column: Ordinal,
        columns: Cardinal,
        reach: Cardinal,
        coverage: Coverage,
        steps: (_ column: Int) -> (within: Int, without: Int)
    ) -> Scalar {
        outline(
            Int(bitPattern: column),
            of: Int(bitPattern: columns),
            out: Int(bitPattern: reach),
            inside: coverage == .covered,
            steps: steps
        )
    }
}

extension Raster {
    @usableFromInline
    @inline(__always)
    static func steps(
        _ row: Int,
        of rows: Int,
        out reach: Int,
        inside: (_ row: Int) -> Bool
    ) -> (within: Int, without: Int) {
        var within = -1
        var without = -1
        var step = 0
        while step <= reach, within < 0 || without < 0 {
            let pair: InlineArray<2, Int> = [row &- step, row &+ step]
            for side in pair.indices {
                let other = pair[side]
                guard other >= 0, other < rows else { continue }
                if inside(other) {
                    if within < 0 { within = step }
                } else if without < 0 {
                    without = step
                }
            }
            step &+= 1
        }
        return (within, without)
    }

    @usableFromInline
    @inline(__always)
    static func outline<Scalar: BinaryFloatingPoint>(
        _ column: Int,
        of columns: Int,
        out reach: Int,
        inside: Bool,
        steps: (_ column: Int) -> (within: Int, without: Int)
    ) -> Scalar {
        var best = Int.max
        var other = Swift.max(column &- reach, 0)
        let last = Swift.min(column &+ reach, columns &- 1)
        while other <= last {
            let across = other &- column
            if across &* across < best {
                let found = steps(other)
                let down = inside ? found.without : found.within
                if down >= 0 { best = Swift.min(best, across &* across &+ down &* down) }
            }
            other &+= 1
        }
        let far: Scalar = best == .max ? Scalar(reach) + Scalar(1) : Scalar(best).squareRoot()
        let half: Scalar = 1 / 2
        return inside ? -(far - half) : far - half
    }
}
