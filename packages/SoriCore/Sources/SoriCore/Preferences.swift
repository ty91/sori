import Foundation

public struct Preferences: @unchecked Sendable {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var terms: [String] {
        get { defaults.stringArray(forKey: "terms") ?? [] }
        nonmutating set { defaults.set(newValue, forKey: "terms") }
    }

    public var microphoneID: String? {
        get { defaults.string(forKey: "microphoneID") }
        nonmutating set { defaults.set(newValue, forKey: "microphoneID") }
    }

    public var shortcutSubmits: Bool {
        get { defaults.bool(forKey: "shortcutSubmits") }
        nonmutating set { defaults.set(newValue, forKey: "shortcutSubmits") }
    }

    public var polishesText: Bool {
        get { defaults.bool(forKey: "polishesText") }
        nonmutating set { defaults.set(newValue, forKey: "polishesText") }
    }

    public var keyTap: KeyTap? {
        get { defaults.data(forKey: "keyTap").flatMap { try? JSONDecoder().decode(KeyTap.self, from: $0) } }
        nonmutating set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: "keyTap") }
    }

    public var hasChosenKeyTap: Bool {
        defaults.object(forKey: "keyTap") != nil
    }

    public static func parseTerms(_ text: String) -> [String] {
        var seen = Set<String>()
        return text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}
