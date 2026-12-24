import Foundation

public protocol SpeechSocket: Sendable {
    func send(text: String) async throws
    func send(audio: Data) async throws
    func receive() async throws -> Data
    func close()
}

public final class SonioxSocket: SpeechSocket {
    private let task: URLSessionWebSocketTask

    public init(apiKey: String, session: URLSession = .shared) {
        var request = URLRequest(url: SonioxConfiguration.endpoint)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        task = session.webSocketTask(with: request)
        task.resume()
    }

    public func send(text: String) async throws {
        try await task.send(.string(text))
    }

    public func send(audio: Data) async throws {
        try await task.send(.data(audio))
    }

    public func receive() async throws -> Data {
        switch try await task.receive() {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: Data()
        }
    }

    public func close() {
        task.cancel(with: .normalClosure, reason: nil)
    }
}
