import AppKit
import SoriUI
import SwiftUI

@MainActor
final class PermissionGuide {
    static let shared = PermissionGuide()

    private static let settingsBundleID = "com.apple.systempreferences"
    private static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )!
    private static let size = NSSize(width: 460, height: 150)
    private static let gap: CGFloat = -26
    private static let launchTimeout = Duration.seconds(10)

    private var panel: NSPanel?
    private var tracking: Task<Void, Never>?

    func start() {
        stop()
        NSWorkspace.shared.open(Self.settingsURL)
        let panel = makePanel()
        self.panel = panel
        tracking = Task {
            let openedAt = ContinuousClock.now
            var hasAppeared = false
            while !Task.isCancelled, !TextInserter.isAllowed {
                if let frame = Self.settingsWindowFrame() {
                    hasAppeared = true
                    place(panel, near: frame)
                } else {
                    panel.orderOut(nil)
                    let isRunning = !NSRunningApplication
                        .runningApplications(withBundleIdentifier: Self.settingsBundleID).isEmpty
                    let hasTimedOut = ContinuousClock.now - openedAt > Self.launchTimeout
                    if !isRunning, hasAppeared || hasTimedOut { break }
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !Task.isCancelled else { return }
            stop()
        }
    }

    func stop() {
        tracking?.cancel()
        tracking = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.contentView = NSHostingView(rootView: PermissionGuideView())
        return panel
    }

    private func place(_ panel: NSPanel, near frame: NSRect) {
        let screen = NSScreen.screens.max { $0.frame.intersection(frame).area < $1.frame.intersection(frame).area }
        let floor = (screen?.visibleFrame.minY ?? 0) + Self.gap
        let origin = NSPoint(
            x: frame.midX - Self.size.width / 2,
            y: max(frame.minY - Self.size.height - Self.gap, floor)
        )
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    private static func settingsWindowFrame() -> NSRect? {
        let processes = NSRunningApplication.runningApplications(withBundleIdentifier: settingsBundleID)
            .map(\.processIdentifier)
        guard
            !processes.isEmpty,
            let primaryHeight = NSScreen.screens.first?.frame.height,
            let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[CFString: Any]]
        else { return nil }
        let bounds = windows
            .filter { window in
                guard let owner = window[kCGWindowOwnerPID] as? pid_t else { return false }
                return processes.contains(owner) && window[kCGWindowLayer] as? Int == 0
            }
            .compactMap { window -> CGRect? in
                guard let value = window[kCGWindowBounds] as? NSDictionary else { return nil }
                return CGRect(dictionaryRepresentation: value)
            }
            .max { $0.area < $1.area }
        guard let bounds, bounds.height > 200 else { return nil }
        return NSRect(x: bounds.minX, y: primaryHeight - bounds.maxY, width: bounds.width, height: bounds.height)
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}

private struct PermissionGuideView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 14) {
            DraggableAppIcon()
                .frame(width: 52, height: 52)
                .phaseAnimator([0, -4]) { icon, offset in
                    icon.offset(y: offset)
                } animation: { _ in .easeInOut(duration: 0.9) }
            RevealText(finalText: "Sori를 위 목록으로 드래그하세요")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.soriInk(colorScheme))
        }
        .padding(.leading, 18)
        .padding(.trailing, 28)
        .frame(height: 78)
        .background { AiryGlass(cornerRadius: 39, lightCenter: CGPoint(x: 44, y: 39)) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DraggableAppIcon: NSViewRepresentable {
    func makeNSView(context: Context) -> AppIconDragView { AppIconDragView() }
    func updateNSView(_ view: AppIconDragView, context: Context) {}
}

private final class AppIconDragView: NSView, NSDraggingSource {
    private let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    private var isDragging = false {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        icon.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: isDragging ? 0.3 : 1)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
        item.setDraggingFrame(bounds, contents: icon)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link, .generic] : []
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        isDragging = true
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        isDragging = false
    }
}
