public import Cardinal

@frozen @usableFromInline
package struct Extent: Hashable, Sendable {
    @usableFromInline
    package let columns: Int
    @usableFromInline
    package let rows: Int
    @usableFromInline
    package let count: Int

    @inlinable
    package init() {
        self.columns = 0
        self.rows = 0
        self.count = 0
    }

    @inlinable
    package init?(_ width: Cardinal, _ height: Cardinal) {
        guard let columns = Int(exactly: width), let rows = Int(exactly: height), columns >= 0, rows >= 0 else { return nil }
        let (count, overflow) = columns.multipliedReportingOverflow(by: rows)
        guard !overflow, count >= 0 else { return nil }
        self.columns = columns
        self.rows = rows
        self.count = count
    }
}
