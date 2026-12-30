import SoriCore
import SoriUI

enum DictationPhase: Equatable {
    case idle
    case listening
    case reconnecting
    case finishing
    case failed(DictationFailure)

    var isActive: Bool {
        switch self {
        case .listening, .reconnecting, .finishing: true
        case .idle, .failed: false
        }
    }

    var mood: RingMood {
        switch self {
        case .listening: .listening
        case .reconnecting: .waiting
        case .idle, .finishing: .converging
        case .failed: .troubled
        }
    }
}

enum DictationFailure: Equatable {
    case missingKey
    case microphoneDenied
    case microphoneUnavailable
    case pasteDenied
    case service(DictationError)
    case polish(PolishError)

    var message: String {
        switch self {
        case .missingKey: "API 키가 없습니다"
        case .microphoneDenied: "마이크 권한이 없습니다"
        case .microphoneUnavailable: "마이크를 사용할 수 없습니다"
        case .pasteDenied: "손쉬운 사용 권한이 없어 클립보드에 복사했습니다"
        case .service(.invalidKey): "API 키가 올바르지 않습니다"
        case .service(.balanceExhausted): "Soniox 잔액이 부족합니다"
        case .service(.rateLimited): "요청이 너무 많습니다"
        case .service(.rejected(let reason)): reason
        case .service(.serviceUnavailable): "Soniox가 응답하지 않습니다"
        case .service(.connectionLost): "연결이 끊겼습니다"
        case .polish(.missingKey): "Claude API 키가 없어 원문을 넣었습니다"
        case .polish(.invalidKey): "Claude API 키가 올바르지 않아 원문을 넣었습니다"
        case .polish(.balanceExhausted): "Claude 잔액이 부족해 원문을 넣었습니다"
        case .polish(.unavailable), .polish(.unusable): "다듬지 못해 원문을 넣었습니다"
        }
    }
}
