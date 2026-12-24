import Foundation

public struct SonioxConfiguration: Equatable, Sendable {
    public static let endpoint = URL(string: "wss://stt-rt.soniox.com/transcribe-websocket")!

    public var model: String
    public var languageHints: [String]
    public var terms: [String]

    public init(model: String = "stt-rt-v6", languageHints: [String] = ["ko", "en"], terms: [String] = []) {
        self.model = model
        self.languageHints = languageHints
        self.terms = terms
    }
}
