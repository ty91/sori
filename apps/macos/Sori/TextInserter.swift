import AppKit
import Carbon.HIToolbox
import SoriCore

@MainActor
enum TextInserter {
    private static let restoreDelay = Duration.milliseconds(500)
    private static let blindDelay = Duration.milliseconds(300)
    private static let arrivalLimit = Duration.milliseconds(700)
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    static func paste(_ text: String, submits: Bool) async -> Bool {
        guard isAllowed, let events = keyPress(kVK_ANSI_V, flags: .maskCommand) else {
            copy(text)
            return false
        }
        let pasteboard = NSPasteboard.general
        let saved = snapshot(of: pasteboard)
        let application = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let caret = application.flatMap(Caret.init)
        let joined = TextJoin.separator(after: caret?.preceding(1)?.last) + text
        pasteboard.clearContents()
        pasteboard.setString(joined, forType: .string)
        pasteboard.setData(Data(), forType: transientType)
        let change = pasteboard.changeCount
        let restoreAt = ContinuousClock.now + restoreDelay
        events.forEach { $0.post(tap: .cghidEventTap) }
        if submits, let application {
            await waitForArrival(of: joined, in: application, from: caret)
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == application {
                keyPress(kVK_Return, flags: [])?.forEach { $0.post(tap: .cghidEventTap) }
            }
        }
        try? await Task.sleep(until: restoreAt)
        if pasteboard.changeCount == change {
            pasteboard.clearContents()
            pasteboard.writeObjects(saved)
        }
        return true
    }

    private static func waitForArrival(of text: String, in application: pid_t, from start: Caret?) async {
        guard let start else {
            try? await Task.sleep(for: blindDelay)
            return
        }
        let ending = String(text.suffix(6))
        let deadline = ContinuousClock.now + arrivalLimit
        while ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(25))
            if let caret = Caret(application: application),
               caret.location > start.location,
               caret.preceding(ending.utf16.count) == ending {
                return
            }
        }
    }

    private static func keyPress(_ key: Int, flags: CGEventFlags) -> [CGEvent]? {
        let source = CGEventSource(stateID: .privateState)
        let events = [true, false].compactMap { isDown in
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: isDown)
            event?.flags = flags
            return event
        }
        return events.count == 2 ? events : nil
    }

    private static func snapshot(of pasteboard: NSPasteboard) -> [NSPasteboardItem] {
        (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
    }
}
