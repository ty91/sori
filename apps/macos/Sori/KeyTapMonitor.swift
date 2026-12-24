import AppKit
import SoriCore

@MainActor
final class KeyTapMonitor {
    var onSignal: ((KeyTapDetector.Signal) -> Void)?
    var isPaused = false {
        didSet { reset() }
    }
    var tap: KeyTap? {
        didSet {
            reset()
            tap == nil ? uninstall() : install()
        }
    }

    private var detector: KeyTapDetector?
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var installation: Task<Void, Never>?
    private var hold: Task<Void, Never>?

    private static let events: [CGEventType] = [
        .keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown,
    ]

    private func reset() {
        hold?.cancel()
        hold = nil
        detector = isPaused ? nil : tap.map(KeyTapDetector.init)
    }

    private func install() {
        guard port == nil, installation == nil else { return }
        installation = Task {
            while !Task.isCancelled, !(TextInserter.isAllowed && listen()) {
                try? await Task.sleep(for: .seconds(1))
            }
            installation = nil
        }
    }

    private func uninstall() {
        installation?.cancel()
        installation = nil
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CFMachPortInvalidate(port) }
        source = nil
        port = nil
    }

    private func listen() -> Bool {
        let mask = Self.events.reduce(CGEventMask(0)) { $0 | 1 << CGEventMask($1.rawValue) }
        let created = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                if let context {
                    let monitor = Unmanaged<KeyTapMonitor>.fromOpaque(context).takeUnretainedValue()
                    MainActor.assumeIsolated { monitor.receive(type, event) }
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let created else { return false }
        port = created
        source = CFMachPortCreateRunLoopSource(nil, created, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)
        return true
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return
        }
        guard detector != nil else { return }
        let time = ProcessInfo.processInfo.systemUptime
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))
        let signals: [KeyTapDetector.Signal]? = switch type {
        case .flagsChanged:
            switch TapKey.change(keyCode: keyCode, flags: flags) {
            case .press(let key, let isAlone): detector?.press(key, isAlone: isAlone, at: time)
            case .release(let key): detector?.release(key, at: time)
            case .other: detector?.interrupt(at: time)
            }
        case .keyDown:
            event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                ? nil
                : detector?.press(keyCode, isAlone: flags.isDisjoint(with: TapKey.chordFlags), at: time)
        case .keyUp:
            detector?.release(keyCode, at: time)
        default:
            detector?.interrupt(at: time)
        }
        signals?.forEach { onSignal?($0) }
        scheduleHold(from: time)
    }

    private func scheduleHold(from time: TimeInterval) {
        hold?.cancel()
        hold = nil
        guard let deadline = detector?.holdDeadline else { return }
        hold = Task {
            try? await Task.sleep(for: .seconds(max(deadline - time, 0)))
            guard !Task.isCancelled else { return }
            detector?.advance(to: max(deadline, ProcessInfo.processInfo.systemUptime)).forEach { onSignal?($0) }
        }
    }
}
