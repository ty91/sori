import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let controller = DictationController()
    private let layout = KeyboardLayout()
    private let foreground = ForegroundSignal.shared
    private var host: UIViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        Trace.begin("keyboard loaded")
        controller.target = self
        let height = view.heightAnchor.constraint(equalToConstant: KeyboardView.height)
        height.priority = UILayoutPriority(999)
        height.isActive = true
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(hostDidBecomeActive), name: .NSExtensionHostDidBecomeActive, object: nil)
        center.addObserver(self, selector: #selector(hostDidEnterBackground), name: .NSExtensionHostDidEnterBackground, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        foreground.restore()
        showContent()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Trace.mark("keyboard appeared")
        controller.microphone.attach(to: view)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        controller.finish()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        Trace.mark("keyboard disappeared")
        rest()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        if layout.showsNextKeyboard != needsInputModeSwitchKey { layout.showsNextKeyboard = needsInputModeSwitchKey }
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        overrideUserInterfaceStyle = textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified
    }

    isolated deinit {
        controller.tearDown()
        controller.microphone.detach()
    }

    @objc private func hostDidBecomeActive() {
        guard viewIfLoaded?.window != nil else { return }
        Trace.mark("host became active")
        foreground.restore()
        if host == nil { showContent() }
        controller.microphone.attach(to: view)
    }

    @objc private func hostDidEnterBackground() {
        Trace.mark("host entered background")
        controller.finish()
        rest()
    }

    private func showContent() {
        hideContent()
        let host = UIHostingController(rootView: KeyboardView(controller: controller, layout: layout, keys: keys))
        host.view.backgroundColor = .clear
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        self.host = host
    }

    private func hideContent() {
        host?.willMove(toParent: nil)
        host?.view.removeFromSuperview()
        host?.removeFromParent()
        host = nil
    }

    private func rest() {
        controller.microphone.detach()
        hideContent()
    }

    private var keys: KeyActions {
        KeyActions(
            nextKeyboard: { [weak self] in self?.advanceToNextInputMode() },
            space: { [weak self] in self?.textDocumentProxy.insertText(" ") },
            delete: { [weak self] in self?.textDocumentProxy.deleteBackward() },
            enter: { [weak self] in self?.textDocumentProxy.insertText("\n") }
        )
    }
}

extension KeyboardViewController: TextTarget {
    var characterBeforeCursor: Character? { textDocumentProxy.documentContextBeforeInput?.last }

    func insert(_ text: String) {
        textDocumentProxy.insertText(text)
    }
}
