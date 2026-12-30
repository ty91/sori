import SwiftUI

@main
struct SoriApp: App {
    init() {
        if let key = ProcessInfo.processInfo.environment["SORI_API_KEY"], !key.isEmpty {
            try? SharedStore.sonioxKey.save(key)
        }
    }

    var body: some Scene {
        WindowGroup {
            SettingsView()
        }
    }
}
