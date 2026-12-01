extension Raster {
    /// The first pass of the distance to an outline, at one point of a column of `rows`: how many whole steps up
    /// or down the nearest point inside and the nearest outside lie, searched out to `reach` steps, or -1 for one
    /// that lies further. `inside` says whether the point at a row of the same column is inside.
    @inlinable
    @inline(__always)
    public static func steps(row: Int, rows: Int, reach: Int, inside: (_ row: Int) -> Bool) -> (within: Int, without: Int) {
        var within = -1
        var without = -1
        var step = 0
        while step <= reach, within < 0 || without < 0 {
            for side in 0..<2 {
                let other = side == 0 ? row &- step : row &+ step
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

    /// The second pass: the signed distance in steps from a point of a row of `columns` to the outline, exact
    /// out to `reach` steps and `reach + 1` beyond, measured from the middle of the step that crosses it, so a
    /// point next to the outline is half a step from it: negative inside, positive outside. `steps` gives the
    /// first pass's answer at each column of the row.
    @inlinable
    @inline(__always)
    public static func outline<Scalar: BinaryFloatingPoint>(
        column: Int,
        columns: Int,
        reach: Int,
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
        let far: Scalar = best == .max ? Scalar(reach) + 1 : Scalar(best).squareRoot()
        let half: Scalar = 1 / 2
        return inside ? -(far - half) : far - half
    }
}
