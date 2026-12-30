import Foundation
import SoriCore

enum SharedStore {
    static let group = "group.dev.taeyoung.sori"

    static var preferences: Preferences {
        Preferences(defaults: UserDefaults(suiteName: group) ?? .standard)
    }

    static let sonioxKey = APIKeyStore(service: "dev.taeyoung.sori", account: "soniox-api-key", accessGroup: group)
}
