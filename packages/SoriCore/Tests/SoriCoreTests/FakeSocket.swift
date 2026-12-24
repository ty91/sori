import Foundation
import Synchronization
@testable import SoriCore

final class FakeSocket: SpeechSocket {
    struct Record {
        var texts: [String] = []
        var audio = Data()
        var isClosed = false
    }

    private let record = Mutex(Record())
    private let incoming: AsyncThrowingStream<Data, Error>
    private let continuation: AsyncThrowingStream<Data, Error>.Continuation
    private let onAudio: @Sendable (FakeSocket, Int) -> Void
    private let onEnd: @Sendable (FakeSocket) -> Void

    init(
        onAudio: @escaping @Sendable (FakeSocket, Int) -> Void = { _, _ in },
        onEnd: @escaping @Sendable (FakeSocket) -> Void = { _ in }
    ) {
        self.onAudio = onAudio
        self.onEnd = onEnd
        (incoming, continuation) = AsyncThrowingStream.makeStream()
    }

    var texts: [String] { record.withLock { $0.texts } }
    var audio: Data { record.withLock { $0.audio } }
    var isClosed: Bool { record.withLock { $0.isClosed } }

    func reply(_ json: String) {
        continuation.yield(Data(json.utf8))
    }

    func drop() {
        continuation.finish(throwing: URLError(.networkConnectionLost))
    }

    func send(text: String) async throws {
        record.withLock { $0.texts.append(text) }
        if text.isEmpty { onEnd(self) }
    }

    func send(audio: Data) async throws {
        let total = record.withLock {
            $0.audio.append(audio)
            return $0.audio.count
        }
        onAudio(self, total)
    }

    func receive() async throws -> Data {
        for try await message in incoming { return message }
        throw URLError(.networkConnectionLost)
    }

    func close() {
        record.withLock { $0.isClosed = true }
        continuation.finish()
    }
}

final class SocketQueue: Sendable {
    private let sockets: Mutex<[FakeSocket]>
    private let opened = Mutex(0)

    init(_ sockets: [FakeSocket]) {
        self.sockets = Mutex(sockets)
    }

    var openedCount: Int { opened.withLock { $0 } }

    func next() -> FakeSocket {
        opened.withLock { $0 += 1 }
        return sockets.withLock { $0.isEmpty ? FakeSocket() : $0.removeFirst() }
    }
}
