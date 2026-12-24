import Foundation

struct SonioxToken: Decodable, Equatable {
    let text: String
    let isFinal: Bool

    var isMarker: Bool { text == "<end>" || text == "<fin>" }

    enum CodingKeys: String, CodingKey {
        case text
        case isFinal = "is_final"
    }
}

struct SonioxResponse: Decodable {
    let tokens: [SonioxToken]?
    let finalAudioMilliseconds: Double?
    let finished: Bool?
    let errorCode: Int?
    let errorType: String?
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case tokens
        case finalAudioMilliseconds = "final_audio_proc_ms"
        case finished
        case errorCode = "error_code"
        case errorType = "error_type"
        case errorMessage = "error_message"
    }
}

struct SonioxStartRequest: Encodable {
    struct Context: Encodable {
        let terms: [String]
    }

    let model: String
    let audioFormat = AudioFormat.encoding
    let sampleRate = AudioFormat.sampleRate
    let channelCount = AudioFormat.channelCount
    let languageHints: [String]?
    let context: Context?

    init(_ configuration: SonioxConfiguration) {
        model = configuration.model
        languageHints = configuration.languageHints.isEmpty ? nil : configuration.languageHints
        context = configuration.terms.isEmpty ? nil : Context(terms: configuration.terms)
    }

    enum CodingKeys: String, CodingKey {
        case model
        case audioFormat = "audio_format"
        case sampleRate = "sample_rate"
        case channelCount = "num_channels"
        case languageHints = "language_hints"
        case context
    }
}
