import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let dictate = Self("dictate", initial: .init(.d, modifiers: [.control, .option]))
    static let cancelDictation = Self("cancelDictation", initial: .init(.escape, modifiers: []))
}
