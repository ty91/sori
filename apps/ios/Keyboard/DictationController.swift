import AVFAudio
import Observation
import SoriCore
import SoriUI

@MainActor
protocol TextTarget: AnyObject {
    var hasFullAccess: Bool { get }
    var characterBeforeCursor: Character? { get }
    func insert(_ text: String)
}

@MainActor
@Observable
final class DictationController {
    private(set) var phase = DictationPhase.idle
    private(set) var transcript = Transcript()

    @ObservationIgnored private(set) var voice = Voice.silence
    @ObservationIgnored weak var target: (any TextTarget)?
    @ObservationIgnored let microphone = WebMicrophone()

    @ObservationIgnored private var session: DictationSession?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var insertion = LiveInsertion()
    @ObservationIgnored private var microphoneFailed = false
    @ObservationIgnored private var longestLength = 0

    func toggle() {
        if phase.canFinish {
            finish()
        } else if !phase.isActive {
            begin()
        }
    }

    func finish() {
        guard phase.canFinish else { return }
        Trace.mark("stop pressed")
        phase = .finishing
        microphone.stop()
    }

    func tearDown() {
        tasks.forEach { $0.cancel() }
        tasks = []
        if let session { Task { await session.cancel() } }
        session = nil
        voice = .silence
    }

    private func begin() {
        Trace.begin("start pressed")
        tearDown()
        transcript = Transcript()
        insertion = LiveInsertion()
        microphoneFailed = false
        longestLength = 0
        guard target?.hasFullAccess == true else { return fail(.fullAccessDenied) }
        guard AVAudioApplication.shared.recordPermission == .granted else { return fail(.microphoneDenied) }
        guard let key = try? SharedStore.sonioxKey.load(), !key.isEmpty else { return fail(.missingKey) }
        let configuration = SonioxConfiguration(terms: SharedStore.preferences.terms)
        let session = DictationSession(configuration: configuration) { SonioxSocket(apiKey: key) }
        self.session = session
        phase = .starting
        let audio = microphone.start()
        tasks = [
            Task { [weak self] in await self?.listen(to: audio, session: session) },
            Task { [weak self] in
                await session.start()
                for await event in session.events {
                    guard !Task.isCancelled else { return }
                    self?.handle(event)
                }
            },
        ]
    }

    private func listen(to audio: AsyncThrowingStream<Data, any Error>, session: DictationSession) async {
        let analyzer = VoiceAnalyzer()
        var byteCount = 0
        var loudest = 0.0
        var voicedByteCount = 0
        do {
            for try await chunk in audio {
                if byteCount == 0 {
                    Trace.mark("first audio")
                    if phase == .starting { phase = .listening }
                }
                byteCount += chunk.count
                voice = analyzer.analyze(chunk)
                loudest = max(loudest, voice.level)
                if voice.level > 0.1 { voicedByteCount += chunk.count }
                await session.append(chunk)
            }
        } catch {
            Trace.mark("microphone failed: \((error as? WebMicrophone.Interrupted)?.reason ?? "\(error)")")
            microphoneFailed = true
        }
        guard !Task.isCancelled else { return }
        Trace.mark("audio ended: \(byteCount / AudioFormat.bytesPerMillisecond)ms, voiced \(voicedByteCount / AudioFormat.bytesPerMillisecond)ms, loudest \(Int(loudest * 100))%")
        voice = .silence
        guard byteCount > 0 else {
            tearDown()
            phase = microphoneFailed ? .failed(.microphoneUnavailable) : .idle
            return
        }
        if phase.isActive { phase = .finishing }
        await session.finish()
    }

    private func handle(_ event: DictationSession.Event) {
        switch event {
        case .transcript(let value):
            if transcript.isEmpty, !value.isEmpty { Trace.mark("first words") }
            transcript = value
            longestLength = max(longestLength, value.text.count)
            insert(value.finalText)
            if phase == .reconnecting { phase = .listening }
        case .reconnecting:
            Trace.mark("reconnecting")
            if phase == .starting || phase == .listening { phase = .reconnecting }
        case .finished(let text):
            Trace.mark("finished: \(text.count) characters, longest \(longestLength)")
            insert(text)
            session = nil
            transcript = Transcript()
            phase = microphoneFailed ? .failed(.microphoneUnavailable) : .idle
        case .failed(let error, let partial):
            Trace.mark("service failed: \(error)")
            insert(partial)
            microphone.stop()
            fail(.service(error))
        }
    }

    private func insert(_ finalText: String) {
        guard let target else { return }
        let addition = insertion.advance(to: finalText, after: target.characterBeforeCursor)
        if !addition.isEmpty { target.insert(addition) }
    }

    private func fail(_ failure: DictationFailure) {
        Trace.mark("failed: \(failure)")
        phase = .failed(failure)
    }
}
