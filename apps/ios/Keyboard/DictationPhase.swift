import SoriCore
import SoriUI

enum DictationPhase: Equatable {
    case idle
    case starting
    case listening
    case reconnecting
    case finishing
    case failed(DictationFailure)

    var isActive: Bool {
        switch self {
        case .starting, .listening, .reconnecting, .finishing: true
        case .idle, .failed: false
        }
    }

    var canFinish: Bool { isActive && self != .finishing }

    var mood: RingMood {
        switch self {
        case .idle: .resting
        case .listening: .listening
        case .starting, .reconnecting: .waiting
        case .finishing: .converging
        case .failed: .troubled
        }
    }
}

enum DictationFailure: Equatable {
    case fullAccessDenied
    case microphoneDenied
    case microphoneUnavailable
    case missingKey
    case service(DictationError)

    var message: String {
        switch self {
        case .fullAccessDenied: "전체 접근이 꺼져 있습니다"
        case .microphoneDenied: "마이크 권한이 없습니다"
        case .microphoneUnavailable: "마이크를 사용할 수 없습니다"
        case .missingKey: "API 키가 없습니다"
        case .service(.invalidKey): "API 키가 올바르지 않습니다"
        case .service(.balanceExhausted): "Soniox 잔액이 부족합니다"
        case .service(.rateLimited): "요청이 너무 많습니다"
        case .service(.rejected(let reason)): reason
        case .service(.serviceUnavailable): "Soniox가 응답하지 않습니다"
        case .service(.connectionLost): "연결이 끊겼습니다"
        }
    }
}
