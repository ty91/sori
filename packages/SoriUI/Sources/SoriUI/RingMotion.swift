import Foundation

public enum RingMood: Equatable, Sendable {
    case resting
    case listening
    case converging
    case waiting
    case troubled

    public var isBright: Bool {
        switch self {
        case .resting, .listening, .converging: true
        case .waiting, .troubled: false
        }
    }
}

struct RingFrame: Equatable {
    var drift = 0.0
    var flow = 0.0
    var voice = Voice.silence
    var vitality = 1.0
    var focus = 0.0
}

private struct Spring {
    private(set) var value = 0.0
    private var velocity = 0.0
    private let frequency: Double
    private let damping: Double

    init(frequency: Double, damping: Double) {
        self.frequency = frequency
        self.damping = damping
    }

    mutating func pull(to target: Double, step: Double, isCalm: Bool) {
        let count = max(Int((step * 240).rounded(.up)), 1)
        let slice = step / Double(count)
        for _ in 0..<count {
            velocity += (frequency * frequency * (target - value) - 2 * (isCalm ? 1 : damping) * frequency * velocity) * slice
            value += velocity * slice
        }
    }
}

struct RingMotion {
    private(set) var frame = RingFrame()
    private var lastTime: TimeInterval?
    private var peak = 0.55
    private var level = Spring(frequency: 20, damping: 0.5)
    private var low = Spring(frequency: 15, damping: 0.4)
    private var mid = Spring(frequency: 20, damping: 0.45)
    private var high = Spring(frequency: 28, damping: 0.55)

    mutating func advance(to time: TimeInterval, voice target: Voice, mood: RingMood, isCalm: Bool) -> RingFrame {
        let step = min(max(time - (lastTime ?? time), 0), 0.1)
        lastTime = time

        let heard = mood == .listening || mood == .resting ? target : .silence
        peak = max(peak - step * 0.03, heard.level, 0.4)
        level.pull(to: min(heard.level / peak, 1), step: step, isCalm: isCalm)
        low.pull(to: min(heard.low / peak, 1), step: step, isCalm: isCalm)
        mid.pull(to: min(heard.mid / peak, 1), step: step, isCalm: isCalm)
        high.pull(to: min(heard.high / peak, 1), step: step, isCalm: isCalm)

        let reach = isCalm ? 0.35 : 1.0
        frame.voice = Voice(
            level: min(max(level.value, 0), 1.2),
            low: min(low.value, 1.2) * reach,
            mid: min(mid.value, 1.2) * reach,
            high: isCalm ? 0 : min(high.value, 1.2)
        )
        frame.focus = follow(frame.focus, mood == .converging ? 1 : 0, step, rise: 0.09, fall: 0.2)
        frame.vitality = follow(frame.vitality, mood.isBright ? 1 : 0, step, rise: 0.25, fall: 0.3)

        let pace = isCalm ? 0.35 : 1.0
        frame.drift += step * pace * (0.8 + frame.voice.level * 0.8)
        frame.flow += step * pace * (1.4 + frame.voice.level * 2.6 + frame.focus * 5)
        return frame
    }

    private func follow(_ value: Double, _ target: Double, _ step: Double, rise: Double, fall: Double) -> Double {
        target + (value - target) * exp(-step / (target > value ? rise : fall))
    }
}
