public enum DictationError: Error, Equatable, Sendable {
    case invalidKey
    case balanceExhausted
    case rateLimited
    case rejected(String)
    case serviceUnavailable
    case connectionLost

    init(code: Int, type: String?, message: String?) {
        self = switch code {
        case 401, 403: .invalidKey
        case 402: .balanceExhausted
        case 429: .rateLimited
        case 408: .connectionLost
        case 500...: .serviceUnavailable
        default: .rejected(message ?? type ?? "\(code)")
        }
    }

    var isRetryable: Bool {
        switch self {
        case .rateLimited, .serviceUnavailable, .connectionLost: true
        case .invalidKey, .balanceExhausted, .rejected: false
        }
    }
}
