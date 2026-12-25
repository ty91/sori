import Foundation

public struct KeyTap: Codable, Equatable, Sendable {
    public static let doubleCommand = KeyTap(keyCode: 55, count: 2)

    public let keyCode: UInt16
    public let count: Int

    public init(keyCode: UInt16, count: Int) {
        self.keyCode = keyCode
        self.count = count
    }
}

public struct KeyTapDetector: Sendable {
    public enum Signal: Equatable, Sendable {
        case began
        case ended
        case cancelled
    }

    public static let tapLimit = 0.3
    public static let gapLimit = 0.3
    public static let holdDelay = 0.2
    public static let regretLimit = 0.5

    public let tap: KeyTap
    public private(set) var holdDeadline: TimeInterval?

    private var completedTaps = 0
    private var releasedAt = -TimeInterval.infinity
    private var pressedAt: TimeInterval?
    private var beganAt: TimeInterval?

    public init(tap: KeyTap) {
        self.tap = tap
    }

    public mutating func press(_ keyCode: UInt16, isAlone: Bool, at time: TimeInterval) -> [Signal] {
        guard keyCode == tap.keyCode, isAlone else { return interrupt(at: time) }
        guard pressedAt == nil else { return [] }
        if time - releasedAt > Self.gapLimit { completedTaps = 0 }
        pressedAt = time
        if tap.count == 1 {
            holdDeadline = time + Self.holdDelay
            return []
        }
        guard completedTaps == tap.count - 1 else { return [] }
        completedTaps = 0
        beganAt = time
        return [.began]
    }

    public mutating func release(_ keyCode: UInt16, at time: TimeInterval) -> [Signal] {
        guard keyCode == tap.keyCode, let start = pressedAt else { return [] }
        pressedAt = nil
        holdDeadline = nil
        if beganAt != nil {
            beganAt = nil
            return [.ended]
        }
        guard time - start <= Self.tapLimit else {
            completedTaps = 0
            return []
        }
        if tap.count == 1 { return [.began, .ended] }
        completedTaps += 1
        releasedAt = time
        return []
    }

    public mutating func interrupt(at time: TimeInterval) -> [Signal] {
        completedTaps = 0
        holdDeadline = nil
        if let start = beganAt, time - start >= Self.regretLimit { return [] }
        pressedAt = nil
        guard beganAt != nil else { return [] }
        beganAt = nil
        return [.cancelled]
    }

    public mutating func advance(to time: TimeInterval) -> [Signal] {
        guard let deadline = holdDeadline, time >= deadline else { return [] }
        holdDeadline = nil
        beganAt = time
        return [.began]
    }
}
