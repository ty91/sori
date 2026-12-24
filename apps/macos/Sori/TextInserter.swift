import AppKit
import Carbon.HIToolbox

@MainActor
enum TextInserter {
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    static func paste(_ text: String) async -> Bool {
        guard isAllowed, let events = pasteEvents() else {
            copy(text)
            return false
        }
        let pasteboard = NSPasteboard.general
        let saved = snapshot(of: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: transientType)
        let change = pasteboard.changeCount
        events.forEach { $0.post(tap: .cghidEventTap) }
        try? await Task.sleep(for: .milliseconds(500))
        if pasteboard.changeCount == change {
            pasteboard.clearContents()
            pasteboard.writeObjects(saved)
        }
        return true
    }

    private static func pasteEvents() -> [CGEvent]? {
        let source = CGEventSource(stateID: .privateState)
        let events = [true, false].compactMap { isDown in
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            event?.flags = .maskCommand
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
