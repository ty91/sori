import Foundation

public actor DictationSession {
    public enum Event: Equatable, Sendable {
        case transcript(Transcript)
        case reconnecting
        case finished(String)
        case failed(DictationError, partial: String)
    }

    public struct Timing: Sendable {
        public var retryDelays: [Duration]
        public var pingInterval: Duration
        public var silenceLimit: Duration

        public init(
            retryDelays: [Duration] = [.milliseconds(200), .seconds(1), .seconds(2), .seconds(4)],
            pingInterval: Duration = .seconds(3),
            silenceLimit: Duration = .seconds(8)
        ) {
            self.retryDelays = retryDelays
            self.pingInterval = pingInterval
            self.silenceLimit = silenceLimit
        }
    }

    public nonisolated let events: AsyncStream<Event>

    private static let maxChunkLength = AudioFormat.bytesPerMillisecond * 1000

    private let configuration: SonioxConfiguration
    private let timing: Timing
    private let makeSocket: @Sendable () -> any SpeechSocket
    private let eventContinuation: AsyncStream<Event>.Continuation
    private var backlog = AudioBacklog()
    private var transcript = Transcript()
    private var isFinishing = false
    private var failedAttempts = 0
    private var lastMessageAt = ContinuousClock.now
    private var wake: AsyncStream<Void>.Continuation?
    private var runTask: Task<Void, Never>?

    public init(
        configuration: SonioxConfiguration,
        timing: Timing = Timing(),
        makeSocket: @escaping @Sendable () -> any SpeechSocket
    ) {
        self.configuration = configuration
        self.timing = timing
        self.makeSocket = makeSocket
        (events, eventContinuation) = AsyncStream.makeStream()
    }

    public func start() {
        guard runTask == nil else { return }
        failedAttempts = 0
        runTask = Task { await run() }
    }

    public func append(_ audio: Data) {
        guard !isFinishing else { return }
        backlog.append(audio)
        wake?.yield()
    }

    public func finish() {
        isFinishing = true
        wake?.yield()
    }

    public func cancel() {
        runTask?.cancel()
        eventContinuation.finish()
    }

    private func run() async {
        defer { runTask = nil }
        while !Task.isCancelled {
            do {
                try await stream()
                eventContinuation.yield(.finished(transcript.finalText))
                eventContinuation.finish()
                return
            } catch {
                guard !Task.isCancelled else { return }
                let failure = error as? DictationError ?? .connectionLost
                transcript.discardProvisional()
                guard failure.isRetryable, failedAttempts < timing.retryDelays.count else {
                    eventContinuation.yield(.failed(failure, partial: transcript.finalText))
                    return
                }
                eventContinuation.yield(.reconnecting)
                let delay = timing.retryDelays[failedAttempts]
                failedAttempts += 1
                try? await Task.sleep(for: delay)
            }
        }
    }

    private func stream() async throws {
        let socket = makeSocket()
        defer { socket.close() }
        let origin = backlog.startOffset
        let (signals, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        wake = continuation
        lastMessageAt = .now
        try await withThrowingTaskGroup(of: Bool.self) { group in
            group.addTask {
                try await self.sendAudio(to: socket, from: origin, signals: signals)
                return false
            }
            group.addTask {
                try await self.receiveResponses(from: socket, origin: origin)
                return true
            }
            group.addTask {
                try await self.monitor(socket)
                return false
            }
            defer {
                group.cancelAll()
                socket.close()
            }
            while let isComplete = try await group.next() {
                if isComplete { return }
            }
        }
    }

    private func sendAudio(to socket: any SpeechSocket, from origin: Int, signals: AsyncStream<Void>) async throws {
        let request = try JSONEncoder().encode(SonioxStartRequest(configuration))
        try await socket.send(text: String(decoding: request, as: UTF8.self))
        var cursor = origin
        var iterator = signals.makeAsyncIterator()
        while true {
            try Task.checkCancellation()
            let chunk = backlog.chunk(from: cursor, maxLength: Self.maxChunkLength)
            if !chunk.isEmpty {
                try await socket.send(audio: chunk)
                cursor += chunk.count
            } else if isFinishing {
                try await socket.send(text: "")
                return
            } else {
                await iterator.next(isolation: self)
            }
        }
    }

    private func receiveResponses(from socket: any SpeechSocket, origin: Int) async throws {
        while true {
            let response = try JSONDecoder().decode(SonioxResponse.self, from: await socket.receive())
            lastMessageAt = .now
            if let code = response.errorCode {
                throw DictationError(code: code, type: response.errorType, message: response.errorMessage)
            }
            if let tokens = response.tokens {
                transcript.apply(tokens)
                eventContinuation.yield(.transcript(transcript))
            }
            if let milliseconds = response.finalAudioMilliseconds, milliseconds > 0 {
                backlog.discard(before: origin + Int(milliseconds) * AudioFormat.bytesPerMillisecond)
                failedAttempts = 0
            }
            if response.finished == true { return }
        }
    }

    private func monitor(_ socket: any SpeechSocket) async throws {
        var id = 0
        while true {
            try await Task.sleep(for: timing.pingInterval)
            guard ContinuousClock.now - lastMessageAt < timing.silenceLimit else {
                throw DictationError.connectionLost
            }
            id += 1
            try await socket.send(text: #"{"type":"ping","id":\#(id)}"#)
        }
    }
}
