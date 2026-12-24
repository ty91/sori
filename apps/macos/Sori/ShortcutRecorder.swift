import AppKit
import KeyboardShortcuts
import SoriCore

@MainActor
@Observable
final class ShortcutRecorder {
    private(set) var isRecording = false
    private(set) var rejections = 0
    private var heldKeys: [String] = []
    private var savedKeys: [String]

    @ObservationIgnored private let trigger: DictationTrigger
    @ObservationIgnored private var detector: KeyTapDetector?
    @ObservationIgnored private var conclusion: Task<Void, Never>?
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var resignation: NSObjectProtocol?

    init(trigger: DictationTrigger) {
        self.trigger = trigger
        savedKeys = trigger.keys
    }

    var keys: [String] { isRecording ? heldKeys : savedKeys }

    func start() {
        guard !isRecording else { return stop() }
        isRecording = true
        heldKeys = []
        detector = nil
        trigger.isPaused = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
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
        conclusion?.cancel()
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignation { NotificationCenter.default.removeObserver(resignation) }
        monitor = nil
        resignation = nil
        trigger.isPaused = false
        savedKeys = trigger.keys
        isRecording = false
    }

    private func receive(_ event: NSEvent) {
        switch event.type {
        case .flagsChanged: receiveModifier(event)
        case .keyUp: _ = detector?.release(event.keyCode, at: event.timestamp)
        default: receiveKey(event)
        }
    }

    private func receiveModifier(_ event: NSEvent) {
        switch TapKey.change(keyCode: event.keyCode, flags: event.modifierFlags) {
        case .press(let key, true):
            press(key, at: event.timestamp)
        case .press(_, false):
            conclusion?.cancel()
            detector = nil
            heldKeys = TapKey.symbols(of: event.modifierFlags)
        case .release(let key):
            _ = detector?.release(key, at: event.timestamp)
            if detector == nil { heldKeys = TapKey.symbols(of: event.modifierFlags) }
        case .other:
            break
        }
    }

    private func receiveKey(_ event: NSEvent) {
        guard !event.isARepeat, let shortcut = KeyboardShortcuts.Shortcut(event: event) else { return }
        let modifiers = event.modifierFlags.intersection(TapKey.chordFlags)
        if modifiers.isEmpty, shortcut.key == .escape { return stop() }
        if modifiers.isEmpty, shortcut.key == .delete { return save { $0.set(nil) } }
        let isFunctionKey = event.specialKey.map { (NSEvent.SpecialKey.f1.rawValue...NSEvent.SpecialKey.f35.rawValue).contains($0.rawValue) } ?? false
        if modifiers.isEmpty, !isFunctionKey { return press(event.keyCode, at: event.timestamp) }
        guard isFunctionKey || modifiers != .shift, !shortcut.isTakenBySystem else {
            rejections += 1
            return
        }
        save { $0.set(shortcut) }
    }

    private func press(_ key: UInt16, at time: TimeInterval) {
        conclusion?.cancel()
        if detector?.tap.keyCode != key { detector = KeyTapDetector(tap: KeyTap(keyCode: key, count: 2)) }
        heldKeys = [TapKey.name(of: key)]
        if detector?.press(key, isAlone: true, at: time) == [.began] {
            return save { $0.set(KeyTap(keyCode: key, count: 2)) }
        }
        conclusion = Task {
            try? await Task.sleep(for: .seconds(KeyTapDetector.tapLimit + KeyTapDetector.gapLimit))
            guard !Task.isCancelled else { return }
            conclude(key)
        }
    }

    private func conclude(_ key: UInt16) {
        detector = nil
        if key == TapKey.function { return save { $0.set(KeyTap(keyCode: key, count: 1)) } }
        heldKeys = TapKey.symbols(of: NSEvent.modifierFlags)
        if heldKeys.isEmpty { rejections += 1 }
    }

    private func save(_ change: (DictationTrigger) -> Void) {
        change(trigger)
        stop()
    }
}
