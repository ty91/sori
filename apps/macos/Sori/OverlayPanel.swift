import AppKit
import SwiftUI

@MainActor
final class OverlayPanel {
    private static let size = NSSize(width: 720, height: 290)
    private static let bottomMargin: CGFloat = 0
    private static let exitDuration = Duration.milliseconds(560)

    private let controller: DictationController
    private let panel: NSPanel
    private let stage = OverlayStage()
    private var exit: Task<Void, Never>?

    init(controller: DictationController) {
        self.controller = controller
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
    }

    func show() {
        exit?.cancel()
        exit = nil
        if !panel.isVisible {
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
            guard let frame = screen?.visibleFrame else { return }
            panel.setFrameOrigin(NSPoint(x: frame.midX - Self.size.width / 2, y: frame.minY + Self.bottomMargin))
            panel.contentView = NSHostingView(rootView: OverlayView(controller: controller, stage: stage))
            panel.orderFrontRegardless()
        }
        stage.isPresented = true
    }

    func hide() {
        guard stage.isPresented else { return }
        stage.isPresented = false
        exit = Task {
            try? await Task.sleep(for: Self.exitDuration)
            guard !Task.isCancelled else { return }
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }
}
