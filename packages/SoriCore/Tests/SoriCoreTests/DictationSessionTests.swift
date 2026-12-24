import Foundation
import Testing
@testable import SoriCore

@Suite(.timeLimit(.minutes(1)))
struct DictationSessionTests {
    private let timing = DictationSession.Timing(
        retryDelays: [.milliseconds(5), .milliseconds(5)],
        pingInterval: .milliseconds(20),
        silenceLimit: .milliseconds(300)
    )

    private func audio(milliseconds: Int, fill: UInt8) -> Data {
        Data(repeating: fill, count: milliseconds * AudioFormat.bytesPerMillisecond)
    }

    private func outcome(of session: DictationSession) async -> [DictationSession.Event] {
        var events: [DictationSession.Event] = []
        for await event in session.events {
            events.append(event)
            if case .failed = event { break }
        }
        return events
    }

    @Test func sendsConfigurationThenAudioThenEnd() async throws {
        let socket = FakeSocket(onEnd: { socket in
            socket.reply(#"{"tokens":[{"text":"안녕","is_final":true},{"text":"하세요.","is_final":true},{"text":"<fin>","is_final":true}],"final_audio_proc_ms":200}"#)
            socket.reply(#"{"tokens":[],"finished":true}"#)
        })
        let session = DictationSession(
            configuration: SonioxConfiguration(terms: ["T3 Code"]),
            timing: timing,
            makeSocket: { socket }
        )
        await session.append(audio(milliseconds: 200, fill: 1))
        await session.start()
        await session.finish()
        let events = await outcome(of: session)

        #expect(events.last == .finished("안녕하세요."))
        #expect(socket.audio == audio(milliseconds: 200, fill: 1))
        #expect(socket.texts.last(where: { !$0.contains("ping") }) == "")
        #expect(socket.isClosed)
        let start = try #require(JSONSerialization.jsonObject(with: Data(socket.texts[0].utf8)) as? [String: Any])
        #expect(start["model"] as? String == "stt-rt-v6")
        #expect(start["audio_format"] as? String == "pcm_s16le")
        #expect(start["sample_rate"] as? Int == 16_000)
        #expect(start["num_channels"] as? Int == 1)
        #expect(start["language_hints"] as? [String] == ["ko", "en"])
        #expect((start["context"] as? [String: Any])?["terms"] as? [String] == ["T3 Code"])
    }

    @Test func resendsOnlyUnconfirmedAudioAfterDrop() async {
        let halfway = AudioFormat.bytesPerMillisecond * 200
        let first = FakeSocket(onAudio: { socket, total in
            guard total >= halfway else { return }
            socket.reply(#"{"tokens":[{"text":"하나 ","is_final":true},{"text":"두","is_final":false}],"final_audio_proc_ms":100}"#)
            socket.drop()
        })
        let second = FakeSocket(onEnd: { socket in
            socket.reply(#"{"tokens":[{"text":"둘","is_final":true}],"final_audio_proc_ms":100}"#)
            socket.reply(#"{"tokens":[],"finished":true}"#)
        })
        let queue = SocketQueue([first, second])
        let session = DictationSession(configuration: SonioxConfiguration(), timing: timing, makeSocket: { queue.next() })
        await session.append(audio(milliseconds: 100, fill: 1))
        await session.append(audio(milliseconds: 100, fill: 2))
        await session.start()
        await session.finish()
        let events = await outcome(of: session)

        #expect(events.contains(.reconnecting))
        #expect(events.last == .finished("하나 둘"))
        #expect(second.audio == audio(milliseconds: 100, fill: 2))
    }

    @Test func stopsImmediatelyWhenKeyIsRejected() async {
        let socket = FakeSocket()
        socket.reply(#"{"tokens":[],"error_code":401,"error_type":"unauthenticated","error_message":"Invalid API key."}"#)
        let queue = SocketQueue([socket])
        let session = DictationSession(configuration: SonioxConfiguration(), timing: timing, makeSocket: { queue.next() })
        await session.start()
        let events = await outcome(of: session)

        #expect(events == [.failed(.invalidKey, partial: "")])
        #expect(queue.openedCount == 1)
    }

    @Test func keepsAudioForRetryAfterGivingUp() async {
        let dead = (0..<3).map { _ in
            let socket = FakeSocket()
            socket.drop()
            return socket
        }
        let recovered = FakeSocket(onEnd: { socket in
            socket.reply(#"{"tokens":[{"text":"살았다","is_final":true}],"final_audio_proc_ms":100}"#)
            socket.reply(#"{"tokens":[],"finished":true}"#)
        })
        let queue = SocketQueue(dead + [recovered])
        let session = DictationSession(configuration: SonioxConfiguration(), timing: timing, makeSocket: { queue.next() })
        await session.append(audio(milliseconds: 100, fill: 7))
        await session.finish()
        await session.start()

        var iterator = session.events.makeAsyncIterator()
        var last: DictationSession.Event?
        while let event = await iterator.next() {
            last = event
            if case .failed = event { break }
        }
        #expect(last == .failed(.connectionLost, partial: ""))

        try? await Task.sleep(for: .milliseconds(20))
        await session.start()
        while let event = await iterator.next() { last = event }
        #expect(last == .finished("살았다"))
        #expect(recovered.audio == audio(milliseconds: 100, fill: 7))
    }

    @Test func reconnectsWhenServerGoesSilent() async {
        let silent = FakeSocket()
        let healthy = FakeSocket(onEnd: { $0.reply(#"{"tokens":[],"finished":true}"#) })
        let queue = SocketQueue([silent, healthy])
        let session = DictationSession(configuration: SonioxConfiguration(), timing: timing, makeSocket: { queue.next() })
        await session.start()
        await session.finish()
        let events = await outcome(of: session)

        #expect(events.first == .reconnecting)
        #expect(events.last == .finished(""))
        #expect(silent.texts.contains { $0.contains("ping") })
    }

    @Test func parsesTerms() {
        #expect(Preferences.parseTerms(" T3 Code \n\n클로드\nT3 Code") == ["T3 Code", "클로드"])
    }
}
