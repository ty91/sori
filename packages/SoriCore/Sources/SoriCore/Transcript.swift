public struct Transcript: Equatable, Sendable {
    public private(set) var finalText = ""
    public private(set) var provisionalText = ""

    public init() {}

    public var text: String { finalText + provisionalText }
    public var isEmpty: Bool { text.allSatisfy(\.isWhitespace) }

    mutating func apply(_ tokens: [SonioxToken]) {
        provisionalText = ""
        for token in tokens where !token.isMarker {
            if token.isFinal {
                finalText += token.text
            } else {
                provisionalText += token.text
            }
        }
    }

    mutating func discardProvisional() {
        provisionalText = ""
    }
}
