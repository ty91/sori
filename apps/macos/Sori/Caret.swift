import ApplicationServices

struct Caret {
    let location: Int
    private let element: AXUIElement

    init?(application: pid_t) {
        let root = AXUIElementCreateApplication(application)
        AXUIElementSetMessagingTimeout(root, 0.2)
        guard let focused = Self.attribute(kAXFocusedUIElementAttribute, of: root) else { return nil }
        element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.2)
        guard let selection = Self.attribute(kAXSelectedTextRangeAttribute, of: element) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selection as! AXValue, .cfRange, &range), range.location >= 0 else { return nil }
        location = range.location
    }

    func preceding(_ count: Int) -> String? {
        let length = min(location, max(count, 2))
        guard length > 0 else { return nil }
        var range = CFRange(location: location - length, length: length)
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var result: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            parameter,
            &result
        )
        guard status == .success, let text = result as? String else { return nil }
        return count < 2 ? text.last.map(String.init) : text
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
