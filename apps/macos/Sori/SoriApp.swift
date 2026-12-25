import SwiftUI

@main
struct SoriApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: delegate.controller, updater: delegate.updater, showSettings: delegate.showSettings)
        } label: {
            Image(nsImage: MenuBarIcon.image(for: delegate.controller.phase))
                .accessibilityLabel("Sori")
        }
    }
}

private struct MenuContent: View {
    let controller: DictationController
    let updater: AppUpdater
    let showSettings: () -> Void

    var body: some View {
        Button(controller.phase.isActive ? "받아쓰기 끝내기" : "받아쓰기 시작") {
            controller.toggle()
        }
        if controller.canRetry {
            Button("다시 시도") { controller.retry() }
        }
        Button("마지막 받아쓰기 복사") { controller.copyLastTranscript() }
            .disabled(controller.lastTranscript.isEmpty)
        Divider()
        Button("설정…", action: showSettings)
        .keyboardShortcut(",")
        if updater.isReadyToInstall {
            Button("새 버전으로 재시작", action: updater.install)
                .disabled(controller.phase.isActive)
        } else {
            Button("업데이트 확인…", action: updater.check)
        }
        Button("Sori 종료") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
