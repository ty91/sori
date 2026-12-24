import Foundation
import Synchronization
import Testing
@testable import SoriCore

private let liveKey = ProcessInfo.processInfo.environment["SONIOX_API_KEY"]
private let liveAudioPath = ProcessInfo.processInfo.environment["SORI_LIVE_PCM"]

@Suite(.enabled(if: liveKey != nil && liveAudioPath != nil), .timeLimit(.minutes(2)))
struct LiveTests {
    private func dictate(isPaced: Bool, dropAfter: Duration? = nil) async throws -> String {
        let key = try #require(liveKey)
        let audio = try Data(contentsOf: URL(filePath: #require(liveAudioPath)))
        let sockets = Mutex<[SonioxSocket]>([])
        let session = DictationSession(configuration: SonioxConfiguration(terms: ["Soniox", "T3 Code"])) {
            let socket = SonioxSocket(apiKey: key)
            sockets.withLock { $0.append(socket) }
            return socket
        }
        let clock = ContinuousClock()
        let began = clock.now
        await session.start()
        let feeder = Task {
            let step = AudioFormat.bytesPerMillisecond * 50
            for offset in stride(from: 0, to: audio.count, by: step) {
                await session.append(audio.subdata(in: offset..<min(offset + step, audio.count)))
                if isPaced { try await Task.sleep(for: .milliseconds(50)) }
            }
            let ended = clock.now
            await session.finish()
            return ended
        }
        if let dropAfter {
            try await Task.sleep(for: dropAfter)
            sockets.withLock { $0.first?.close() }
        }
        var firstText: ContinuousClock.Instant?
        var result: String?
        for await event in session.events {
            switch event {
            case .transcript(let transcript):
                if firstText == nil, !transcript.isEmpty { firstText = clock.now }
            case .reconnecting:
                print("reconnecting at \(clock.now - began)")
            case .finished(let text):
                result = text
            case .failed(let error, let partial):
                Issue.record("\(error) \(partial)")
                return partial
            }
        }
        let ended = try await feeder.value
        print("first text \(firstText.map { $0 - began } ?? .zero), tail \(clock.now - ended), sockets \(sockets.withLock { $0.count })")
        print("text: \(result ?? "")")
        return try #require(result)
    }

    @Test func pacedLikeSpeech() async throws {
        #expect(try await !dictate(isPaced: true).isEmpty)
    }

    @Test func fasterThanRealTime() async throws {
        #expect(try await !dictate(isPaced: false).isEmpty)
    }

    @Test func survivesDrop() async throws {
        #expect(try await !dictate(isPaced: true, dropAfter: .seconds(5)).isEmpty)
    }
}
