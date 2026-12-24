import SwiftUI

public struct OrbView: View {
    private final class Engine {
        var motion = OrbMotion()
    }

    private let mood: OrbMood
    private let voice: @MainActor () -> Voice

    @State private var engine = Engine()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public static let bodyRatio = 0.5

    private var framesPerSecond: Double { mood == .resting ? 30 : 60 }

    public init(mood: OrbMood = .resting, voice: @escaping @MainActor () -> Voice = { .silence }) {
        self.mood = mood
        self.voice = voice
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / framesPerSecond)) { context in
            let frame = engine.motion.advance(
                to: context.date.timeIntervalSinceReferenceDate,
                voice: voice(),
                mood: mood,
                isCalm: reduceMotion
            )
            OrbCanvas(frame: frame)
        }
        .accessibilityHidden(true)
    }
}

struct OrbCanvas: View {
    let frame: OrbFrame

    var body: some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(.white)
                .colorEffect(
                    ShaderLibrary.bundle(.module).soriOrb(
                        .float2(geometry.size),
                        .float(frame.drift),
                        .float(frame.flow),
                        .float(frame.voice.level),
                        .float3(frame.voice.low, frame.voice.mid, frame.voice.high),
                        .float(frame.vitality),
                        .float(frame.focus)
                    )
                )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
