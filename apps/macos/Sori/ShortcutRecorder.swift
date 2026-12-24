import AppKit
import KeyboardShortcuts

@MainActor
@Observable
final class ShortcutRecorder {
    private(set) var isRecording = false
    private(set) var rejections = 0
    private var heldKeys: [String] = []
    private var savedKeys = ShortcutRecorder.keys(of: KeyboardShortcuts.getShortcut(for: .dictate))

    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var resignation: NSObjectProtocol?

    var keys: [String] { isRecording ? heldKeys : savedKeys }

    func start() {
        guard !isRecording else { return stop() }
        isRecording = true
        heldKeys = []
        KeyboardShortcuts.isEnabled = false
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            MainActor.assumeIsolated { self?.receive(event) }
            return nil
        }
        resignation = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func stop() {
        guard isRecording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignation { NotificationCenter.default.removeObserver(resignation) }
        monitor = nil
        resignation = nil
        KeyboardShortcuts.isEnabled = true
        isRecording = false
    }

    private func receive(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.control, .option, .shift, .command])
        guard event.type == .keyDown else {
            heldKeys = Self.symbols(of: modifiers)
            return
        }
        guard !event.isARepeat, let shortcut = KeyboardShortcuts.Shortcut(event: event) else { return }
        if modifiers.isEmpty, shortcut.key == .escape { return stop() }
        if modifiers.isEmpty, shortcut.key == .delete { return save(nil) }
        let isFunctionKey = event.specialKey.map { (NSEvent.SpecialKey.f1.rawValue...NSEvent.SpecialKey.f35.rawValue).contains($0.rawValue) } ?? false
        guard isFunctionKey || !modifiers.subtracting(.shift).isEmpty, !shortcut.isTakenBySystem else {
            rejections += 1
            return
        }
        save(shortcut)
    }

    private func save(_ shortcut: KeyboardShortcuts.Shortcut?) {
        KeyboardShortcuts.setShortcut(shortcut, for: .dictate)
        savedKeys = Self.keys(of: shortcut)
        stop()
    }

    private static func keys(of shortcut: KeyboardShortcuts.Shortcut?) -> [String] {
        guard let shortcut else { return [] }
        let modifiers = symbols(of: shortcut.modifiers)
        let key = shortcut.description.trimmingPrefix { modifiers.contains(String($0)) }
        return modifiers + [String(key)]
    }

    private static func symbols(of modifiers: NSEvent.ModifierFlags) -> [String] {
        let all: [(NSEvent.ModifierFlags, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return all.filter { modifiers.contains($0.0) }.map(\.1)
    }
}
