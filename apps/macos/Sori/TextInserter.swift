import AppKit
import Carbon.HIToolbox
import SoriCore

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
        let joined = TextJoin.separator(after: characterBeforeCursor()) + text
        pasteboard.clearContents()
        pasteboard.setString(joined, forType: .string)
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

    private static func characterBeforeCursor() -> Character? {
        guard let application = NSWorkspace.shared.frontmostApplication else { return nil }
        let root = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.2)
        guard let focused = attribute(kAXFocusedUIElementAttribute, of: root) else { return nil }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.2)
        guard let selection = attribute(kAXSelectedTextRangeAttribute, of: element) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selection as! AXValue, .cfRange, &range), range.location > 0 else { return nil }
        let length = min(range.location, 2)
        var preceding = CFRange(location: range.location - length, length: length)
        guard let parameter = AXValueCreate(.cfRange, &preceding) else { return nil }
        var result: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            parameter,
            &result
        )
        return status == .success ? (result as? String)?.last : nil
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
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
