import AppKit
import Observation
import Sparkle

@MainActor
@Observable
final class AppUpdater: NSObject {
    private(set) var isReadyToInstall = false

    @ObservationIgnored private var installation: (() -> Void)?
    @ObservationIgnored private lazy var sparkle = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: self,
        userDriverDelegate: nil
    )

    func start() {
        sparkle.startUpdater()
    }

    func check() {
        NSApp.activate()
        sparkle.checkForUpdates(nil)
    }

    func install() {
        installation?()
    }
}

extension AppUpdater: SPUUpdaterDelegate {
    func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        installation = immediateInstallHandler
        isReadyToInstall = true
        return true
    }
}
