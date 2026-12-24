import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let dictate = Self("dictate", initial: .init(.d, modifiers: [.control, .option]))
    static let submitDictation = Self("submitDictation", initial: .init(.return, modifiers: []))
    static let cancelDictation = Self("cancelDictation", initial: .init(.escape, modifiers: []))
}
