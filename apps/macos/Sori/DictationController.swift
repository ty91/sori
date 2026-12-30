import AVFoundation
import KeyboardShortcuts
import Observation
import SoriCore
import SoriUI

@MainActor
@Observable
final class DictationController {
    private(set) var phase = DictationPhase.idle {
        didSet { phaseDidChange() }
    }
    private(set) var transcript = Transcript()
    private(set) var lastTranscript = ""
    private(set) var canRetry = false

    @ObservationIgnored private(set) var voice = Voice.silence
    @ObservationIgnored let preferences = Preferences()
    @ObservationIgnored private(set) lazy var trigger = DictationTrigger(preferences: preferences)
    @ObservationIgnored let keyStore = APIKeyStore(service: "dev.taeyoung.sori", account: "soniox-api-key")
    @ObservationIgnored let claudeKeyStore = APIKeyStore(service: "dev.taeyoung.sori", account: "claude-api-key")

    @ObservationIgnored private var capture: MicrophoneCapture?
    @ObservationIgnored private var session: DictationSession?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var dismissal: Task<Void, Never>?
    @ObservationIgnored private var pressedAt: ContinuousClock.Instant?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var submits = false
    @ObservationIgnored private var isSubmitting = false {
        didSet { updateDictationKeys() }
    }
    @ObservationIgnored private lazy var overlay = OverlayPanel(controller: self)

    private static let holdThreshold = Duration.milliseconds(500)

    init() {
        if let key = ProcessInfo.processInfo.environment["SORI_API_KEY"], !key.isEmpty {
            try? keyStore.save(key)
        }
        if let key = ProcessInfo.processInfo.environment["SORI_CLAUDE_API_KEY"], !key.isEmpty {
            try? claudeKeyStore.save(key)
        }
        trigger.onPress = { [weak self] in self?.shortcutPressed() }
        trigger.onRelease = { [weak self] in self?.shortcutReleased() }
        trigger.onRegret = { [weak self] in self?.shortcutRegretted() }
        KeyboardShortcuts.onKeyDown(for: .cancelDictation) { [weak self] in self?.cancel() }
        KeyboardShortcuts.onKeyDown(for: .submitDictation) { [weak self] in self?.enterPressed() }
        KeyboardShortcuts.disable(.cancelDictation, .submitDictation)
    }

    func toggle() {
        switch phase {
        case .idle, .failed: begin()
        case .listening, .reconnecting: finish()
        case .finishing: break
        }
    }

    func cancel() {
        generation += 1
        remember(transcript.text)
        tearDown()
        phase = .idle
    }

    func retry() {
        guard canRetry, let session else { return }
        canRetry = false
        submits = false
        phase = .finishing
        Task { await session.start() }
    }

    func copyLastTranscript() {
        TextInserter.copy(lastTranscript)
    }

    private func shortcutPressed() {
        guard phase != .finishing else { return }
        guard !phase.isActive else { return finishWithShortcut() }
        begin()
        pressedAt = .now
    }

    private func shortcutReleased() {
        guard let start = pressedAt else { return }
        pressedAt = nil
        if ContinuousClock.now - start >= Self.holdThreshold { finishWithShortcut() }
    }

    private func shortcutRegretted() {
        guard pressedAt != nil else { return }
        pressedAt = nil
        cancel()
    }

    private func begin() {
        generation += 1
        let current = generation
        tearDown()
        transcript = Transcript()
        submits = false
        phase = .listening
        Task {
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                return fail(.microphoneDenied, generation: current)
            }
            guard current == generation else { return }
            do {
                guard let key = try keyStore.load(), !key.isEmpty else {
                    return fail(.missingKey, generation: current)
                }
                try startSession(key: key, generation: current)
            } catch is APIKeyStore.KeychainError {
                fail(.missingKey, generation: current)
            } catch {
                fail(.microphoneUnavailable, generation: current)
            }
        }
    }

    private func startSession(key: String, generation current: Int) throws {
        let capture = try MicrophoneCapture(microphoneID: preferences.microphoneID)
        let session = DictationSession(configuration: SonioxConfiguration(terms: preferences.terms)) {
            SonioxSocket(apiKey: key)
        }
        self.capture = capture
        self.session = session
        let shouldFinish = phase == .finishing
        tasks = [
            Task {
                let analyzer = VoiceAnalyzer()
                for await chunk in capture.audio {
                    voice = analyzer.analyze(chunk)
                    await session.append(chunk)
                }
                voice = .silence
                await session.finish()
            },
            Task {
                await session.start()
                for await event in session.events {
                    guard current == generation else { return }
                    await handle(event)
                }
            },
        ]
        capture.start()
        if shouldFinish { capture.stop() }
    }

    private func finishWithShortcut() {
        guard phase == .listening || phase == .reconnecting else { return }
        submits = preferences.shortcutSubmits
        finish()
    }

    private func enterPressed() {
        guard phase.isActive else { return }
        submits = !preferences.shortcutSubmits
        finish()
    }

    private func finish() {
        guard phase == .listening || phase == .reconnecting else { return }
        phase = .finishing
        capture?.stop()
    }

    private func handle(_ event: DictationSession.Event) async {
        switch event {
        case .transcript(let value):
            transcript = value
            if phase == .reconnecting { phase = .listening }
        case .reconnecting:
            if phase == .listening { phase = .reconnecting }
        case .finished(let text):
            session = nil
            capture = nil
            await deliver(text)
        case .failed(let error, let partial):
            remember(partial)
            capture?.stop()
            canRetry = true
            phase = .failed(.service(error))
        }
    }

    private func deliver(_ text: String) async {
        let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else {
            phase = .idle
            return
        }
        remember(result)
        let current = generation
        let (polished, polishError) = await polish(result)
        guard current == generation else { return }
        phase = .idle
        isSubmitting = submits
        let isPasted = await TextInserter.paste(polished, submits: submits)
        isSubmitting = false
        guard current == generation else { return }
        if !isPasted {
            phase = .failed(.pasteDenied)
        } else if let polishError {
            phase = .failed(.polish(polishError))
        }
    }

    private func polish(_ text: String) async -> (String, PolishError?) {
        guard preferences.polishesText else { return (text, nil) }
        do {
            guard let key = try claudeKeyStore.load(), !key.isEmpty else { return (text, .missingKey) }
            return (try await TextPolisher(apiKey: key, terms: preferences.terms).polish(text), nil)
        } catch let error as PolishError {
            return (text, error)
        } catch {
            return (text, .unavailable)
        }
    }

    private func remember(_ text: String) {
        let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !result.isEmpty { lastTranscript = result }
    }

    private func fail(_ failure: DictationFailure, generation current: Int) {
        guard current == generation else { return }
        phase = .failed(failure)
    }

    private func tearDown() {
        tasks.forEach { $0.cancel() }
        tasks = []
        capture?.stop()
        capture = nil
        if let session { Task { await session.cancel() } }
        session = nil
        canRetry = false
        voice = .silence
    }

    private func updateDictationKeys() {
        if phase.isActive {
            KeyboardShortcuts.enable(.cancelDictation)
        } else {
            KeyboardShortcuts.disable(.cancelDictation)
        }
        if phase.isActive, !isSubmitting {
            KeyboardShortcuts.enable(.submitDictation)
        } else {
            KeyboardShortcuts.disable(.submitDictation)
        }
    }

    private func phaseDidChange() {
        dismissal?.cancel()
        updateDictationKeys()
        switch phase {
        case .idle:
            overlay.hide()
        case .listening, .reconnecting, .finishing:
            overlay.show()
        case .failed:
            overlay.show()
            dismissal = Task {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                overlay.hide()
            }
        }
    }
}
