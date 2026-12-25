import KeyboardShortcuts
import SoriCore

@MainActor
final class DictationTrigger {
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    var onRegret: (() -> Void)?

    private let preferences: Preferences
    private let monitor = KeyTapMonitor()

    init(preferences: Preferences) {
        self.preferences = preferences
        KeyboardShortcuts.onKeyDown(for: .dictate) { [weak self] in self?.onPress?() }
        KeyboardShortcuts.onKeyUp(for: .dictate) { [weak self] in self?.onRelease?() }
        monitor.onSignal = { [weak self] signal in
            switch signal {
            case .began: self?.onPress?()
            case .ended: self?.onRelease?()
            case .cancelled: self?.onRegret?()
            }
        }
        if !preferences.hasChosenKeyTap, KeyboardShortcuts.getShortcut(for: .dictate) == nil {
            preferences.keyTap = .doubleCommand
        }
        monitor.tap = preferences.keyTap
    }

    var isPaused = false {
        didSet {
            KeyboardShortcuts.isEnabled = !isPaused
            monitor.isPaused = isPaused
        }
    }

    var keys: [String] {
        if let tap = preferences.keyTap {
            return Array(repeating: TapKey.name(of: tap.keyCode), count: tap.count)
        }
        guard let shortcut = KeyboardShortcuts.getShortcut(for: .dictate) else { return [] }
        let modifiers = TapKey.symbols(of: shortcut.modifiers)
        return modifiers + [String(shortcut.description.trimmingPrefix { modifiers.contains(String($0)) })]
    }

    func set(_ shortcut: KeyboardShortcuts.Shortcut?) {
        KeyboardShortcuts.setShortcut(shortcut, for: .dictate)
        preferences.keyTap = nil
        monitor.tap = nil
    }

    func set(_ tap: KeyTap) {
        KeyboardShortcuts.setShortcut(nil, for: .dictate)
        preferences.keyTap = tap
        monitor.tap = tap
    }
}
