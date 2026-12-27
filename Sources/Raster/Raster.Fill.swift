public import Direction

extension Raster {
    @usableFromInline
    internal struct Fill<Scalar: BinaryFloatingPoint> {
        @usableFromInline
        internal let rule: Direction::Direction.Winding.Rule
        @usableFromInline
        internal let origin: Int
        @usableFromInline
        internal var cells: [Cell]
        @usableFromInline
        internal var bands = 0
        @usableFromInline
        internal var active: [Side] = []
        @usableFromInline
        internal var entries: [(above: Scalar, below: Scalar, turn: Int)] = []
        @usableFromInline
        internal var order: [(above: Scalar, below: Scalar, turn: Int)] = []

        @inlinable
        internal init(rule: Direction::Direction.Winding.Rule, origin: Int, span: Int) {
            self.rule = rule
            self.origin = origin
            self.cells = [Cell](repeating: Cell(), count: Swift.max(span &+ 1, 1))
        }
    }
}

extension Raster.Fill {
    @inlinable
    internal mutating func add(above: Scalar, below: Scalar, height: Scalar, sign: Int) {
        let span = cells.count &- 1
        let base = Scalar(origin)
        let low = Swift.min(above, below) - base
        let high = Swift.max(above, below) - base
        let first = Raster.whole(low, .down, from: 0, to: span)
        let end = Raster.whole(high, .up, from: 0, to: span)
        if end > first {
            let rate = height / (high - low)
            if high > low, rate.isFinite {
                for column in stride(from: first, to: end, by: 1) {
                    let left = Swift.max(low, Scalar(column))
                    let right = Swift.min(high, Scalar(column &+ 1))
                    let entered = (left - low) * rate
                    let departed = right == high ? height : (right - low) * rate
                    let inside = entered + (departed - entered) * (Scalar(column &+ 1) - (left + right) / 2)
                    touch(column, sign > 0 ? inside : -inside)
                }
            } else {
                let inside = height * (Scalar(first &+ 1) - low)
                touch(first, sign > 0 ? inside : -inside)
            }
        }
        cells[end].cover += sign > 0 ? height : -height
        cells[end].full &+= sign
    }

    @inlinable
    @inline(__always)
    internal mutating func touch(_ column: Int, _ inside: Scalar) {
        cells[column].area += inside
        cells[column].touched = true
    }

    @inlinable
    internal mutating func band(from upper: Scalar, to lower: Scalar, splitting: Bool) {
        entries.removeAll(keepingCapacity: true)
        for side in active where side.top.y <= upper && side.bottom.y >= lower {
            entries.append((side.x(at: upper), side.x(at: lower), side.turn))
        }
        if splitting, entries.count > 1 {
            entries.sort { ($0.above, $0.below) < ($1.above, $1.below) }
            var cuts: [Scalar] = []
            order.removeAll(keepingCapacity: true)
            for right in entries {
                var passed = 0
                for left in order.reversed() {
                    guard left.below > right.below else { break }
                    let apart = right.above - left.above
                    let cut = upper + (lower - upper) * apart / (apart + (left.below - right.below))
                    if cut > upper, cut < lower { cuts.append(cut) }
                    passed &+= 1
                }
                order.insert(right, at: order.count &- passed)
            }
            if !cuts.isEmpty {
                cuts.sort()
                var previous = upper
                for cut in cuts where cut > previous {
                    band(from: previous, to: cut, splitting: false)
                    previous = cut
                }
                band(from: previous, to: lower, splitting: false)
                return
            }
        }
        if !splitting || entries.count > 1 {
            entries.sort { ($0.above + $0.below, $0.above) < ($1.above + $1.below, $1.above) }
        }
        let height = lower - upper
        var winding = 0
        var inside = false
        var rest = entries[...]
        while let entry = rest.popFirst() {
            winding &+= entry.turn
            if let next = rest.first, next.above == entry.above, next.below == entry.below { continue }
            let within = rule.contains(Direction::Direction.Winding.Number(exactly: winding))
            if within != inside {
                add(above: entry.above, below: entry.below, height: height, sign: within ? 1 : -1)
                inside = within
            }
        }
        bands &+= 1
    }

    @inlinable
    internal mutating func sweep(_ row: Int) {
        let upper = Scalar(row)
        let lower = Scalar(row &+ 1)
        var levels: [Scalar] = []
        for side in active {
            if side.top.y > upper, side.top.y < lower { levels.append(side.top.y) }
            if side.bottom.y > upper, side.bottom.y < lower { levels.append(side.bottom.y) }
        }
        levels.sort()
        levels.append(lower)
        bands = 0
        var previous = upper
        for level in levels where level > previous {
            band(from: previous, to: level, splitting: true)
            previous = level
        }
    }
}

extension Raster.Fill where Pixel: BinaryFloatingPoint {
    @inlinable
    internal mutating func write(into output: inout Raster, left: Int, row: Int) {
        var run: Scalar = 0
        var count = 0
        let span = cells.count &- 1
        for column in cells.indices {
            let cell = cells[column]
            cells[column] = Cell()
            run += cell.cover
            count &+= cell.full
            let value = cell.touched ? run + cell.area : count == bands ? 1 : count == 0 ? 0 : run
            if value > 0, column < span { output[column: left &+ column, row: row] = value < 1 ? Pixel(value) : 1 }
        }
    }

    @inlinable
    internal static func coverage(
        of sides: [Side],
        rule: Direction::Direction.Winding.Rule,
        left: Int,
        top: Int,
        _ extent: Extent
    ) -> Raster {
        var output = Raster(extent, repeating: 0)
        let (right, floor) = (left &+ extent.columns, top &+ extent.rows)
        let ceiling = Scalar(top)
        let ground = Scalar(floor)
        let wall = Scalar(right)
        var kept = sides.filter { $0.bottom.y > ceiling && $0.top.y < ground }
        guard var lowest = kept.first?.low, var highest = kept.first?.high, var deepest = kept.first?.bottom.y else {
            return output
        }
        for side in kept {
            lowest = Swift.min(lowest, side.low)
            highest = Swift.max(highest, side.high)
            deepest = Swift.max(deepest, side.bottom.y)
        }
        kept.removeAll { $0.low >= wall }
        kept.sort { $0.top.y < $1.top.y }
        guard let highestTop = kept.first?.top.y else { return output }
        let firstColumn = Raster.whole(lowest, .down, from: left, to: right)
        let endColumn = Raster.whole(highest, .up, from: left, to: right)
        let firstRow = Raster.whole(highestTop, .down, from: top, to: floor)
        let endRow = Raster.whole(deepest, .up, from: top, to: floor)
        guard firstColumn < endColumn else { return output }

        var fill = Self(rule: rule, origin: firstColumn, span: endColumn &- firstColumn)
        var waiting = kept[...]
        for row in stride(from: firstRow, to: endRow, by: 1) {
            let upper = Scalar(row)
            let lower = Scalar(row &+ 1)
            fill.active.removeAll { $0.bottom.y <= upper }
            while let next = waiting.first, next.top.y < lower {
                if next.bottom.y > upper { fill.active.append(next) }
                waiting = waiting.dropFirst()
            }
            if !fill.active.isEmpty {
                fill.sweep(row)
                fill.write(into: &output, left: firstColumn &- left, row: row &- top)
            }
        }
        return output
    }
}
