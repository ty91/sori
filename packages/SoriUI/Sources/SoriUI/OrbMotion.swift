import Foundation

public enum OrbMood: Equatable, Sendable {
    case resting
    case listening
    case converging
    case waiting
    case troubled

    public var isWarm: Bool {
        switch self {
        case .resting, .listening, .converging: true
        case .waiting, .troubled: false
        }
    }
}

struct OrbFrame: Equatable {
    var drift = 0.0
    var flow = 0.0
    var voice = Voice.silence
    var vitality = 1.0
    var focus = 0.0
}

struct OrbMotion {
    private(set) var frame = OrbFrame()
    private var lastTime: TimeInterval?
    private var peak = 0.55

    mutating func advance(to time: TimeInterval, voice target: Voice, mood: OrbMood, isCalm: Bool) -> OrbFrame {
        let step = min(max(time - (lastTime ?? time), 0), 0.1)
        lastTime = time

        let heard = mood == .listening ? target : .silence
        peak = max(peak - step * 0.03, heard.level, 0.4)
        frame.voice.level = follow(frame.voice.level, heard.level / peak, step, rise: 0.05, fall: 0.28)
        frame.voice.low = follow(frame.voice.low, heard.low / peak, step, rise: 0.06, fall: 0.34)
        frame.voice.mid = follow(frame.voice.mid, heard.mid / peak, step, rise: 0.045, fall: 0.24)
        frame.voice.high = follow(frame.voice.high, heard.high / peak, step, rise: 0.03, fall: 0.16)

        frame.focus = follow(frame.focus, mood == .converging ? 1 : 0, step, rise: 0.12, fall: 0.25)
        frame.vitality = follow(frame.vitality, vitality(for: mood), step, rise: 0.25, fall: 0.35)

        let pace = isCalm ? 0.35 : 1.0
        frame.drift += step * pace * (0.55 + frame.voice.level * 0.5)
        frame.flow += step * pace * (0.75 + frame.voice.level * 2.4 + frame.focus * 5)
        if isCalm {
            frame.voice.low *= 0.4
            frame.voice.mid *= 0.4
            frame.voice.high = 0
        }
        return frame
    }

    private func vitality(for mood: OrbMood) -> Double {
        switch mood {
        case .resting, .listening, .converging: 1
        case .waiting: 0.3
        case .troubled: 0.12
        }
    }

    private func follow(_ value: Double, _ target: Double, _ step: Double, rise: Double, fall: Double) -> Double {
        let goal = min(target, 1)
        return goal + (value - goal) * exp(-step / (goal > value ? rise : fall))
    }
}
