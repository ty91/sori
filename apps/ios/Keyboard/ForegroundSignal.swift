import UIKit

@MainActor
final class ForegroundSignal: NSObject {
    static let shared = ForegroundSignal()

    private var isInBackground = false

    private override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    func restore() {
        guard isInBackground else { return }
        Trace.mark("foreground restored")
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @objc private func didEnterBackground() {
        isInBackground = true
    }

    @objc private func willEnterForeground() {
        isInBackground = false
    }
}
