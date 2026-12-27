public enum TableHAlign: String, Sendable, Equatable {
    case left
    case center
    case right
}

public enum TableColumnWidth: Sendable, Equatable {
    case auto
    case fixedPt(Double)
}

public struct TableColumnSpec: Sendable, Equatable {
    public var align: TableHAlign
    public var width: TableColumnWidth
}

public enum TableRulesStyle: String, Sendable, Equatable {
    case rows
    case all
    case frame
    case none
}

public struct TableCell: Sendable {
    public var inlines: [Inline]
    public var colspan: Int
    public var rowspan: Int
    public var align: TableHAlign?

    public init(inlines: [Inline], colspan: Int = 1, rowspan: Int = 1, align: TableHAlign? = nil) {
        self.inlines = inlines
        self.colspan = max(1, colspan)
        self.rowspan = max(1, rowspan)
        self.align = align
    }
}
