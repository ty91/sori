public struct LiveInsertion: Sendable {
    private var insertedCount = 0

    public init() {}

    public mutating func advance(to finalText: String, after previous: Character?) -> String {
        let text = finalText.drop(while: \.isWhitespace)
        let trailing = text.reversed().prefix(while: \.isWhitespace).count
        let settled = text.dropLast(trailing)
        guard settled.count > insertedCount else { return "" }
        let addition = String(settled.dropFirst(insertedCount))
        let separator = insertedCount == 0 ? TextJoin.separator(after: previous) : ""
        insertedCount = settled.count
        return separator + addition
    }
}
