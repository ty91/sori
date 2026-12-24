import AppKit
import KeyboardShortcuts

@MainActor
enum TapKey {
    enum Change {
        case press(UInt16, isAlone: Bool)
        case release(UInt16)
        case other
    }

    static let function: UInt16 = 63
    static let chordFlags: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    private static let modifiers: [(keyCodes: [UInt16], flag: NSEvent.ModifierFlags, symbol: String)] = [
        ([59, 62], .control, "⌃"),
        ([58, 61], .option, "⌥"),
        ([56, 60], .shift, "⇧"),
        ([55, 54], .command, "⌘"),
        ([function], .function, "fn"),
    ]

    static func change(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Change {
        guard let modifier = modifiers.first(where: { $0.keyCodes.contains(keyCode) }) else { return .other }
        let key = modifier.keyCodes[0]
        guard flags.contains(modifier.flag) else { return .release(key) }
        return .press(key, isAlone: flags.intersection(chordFlags.union(.function)) == modifier.flag)
    }

    static func symbols(of flags: NSEvent.ModifierFlags) -> [String] {
        modifiers.filter { chordFlags.contains($0.flag) && flags.contains($0.flag) }.map(\.symbol)
    }

    static func name(of keyCode: UInt16) -> String {
        modifiers.first { $0.keyCodes.contains(keyCode) }?.symbol
            ?? KeyboardShortcuts.Shortcut(carbonKeyCode: Int(keyCode)).description
    }
}
