public enum TextJoin {
    private static let openers: Set<Character> = ["(", "[", "{", "<", "\"", "'", "“", "‘", "「", "『", "/", "@", "#", "\u{200B}", "\u{FEFF}"]

    public static func separator(after character: Character?) -> String {
        guard let character, !character.isWhitespace, !openers.contains(character) else { return "" }
        return " "
    }
}
