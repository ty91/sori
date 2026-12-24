import SwiftUI

public struct RingView: View {
    private final class Engine {
        var motion = RingMotion()
    }

    private let mood: RingMood
    private let voice: @MainActor () -> Voice

    @State private var engine = Engine()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(mood: RingMood = .resting, voice: @escaping @MainActor () -> Voice = { .silence }) {
        self.mood = mood
        self.voice = voice
    }

    private var framesPerSecond: Double { mood == .resting ? 30 : 60 }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / framesPerSecond)) { context in
            let frame = engine.motion.advance(
                to: context.date.timeIntervalSinceReferenceDate,
                voice: voice(),
                mood: mood,
                isCalm: reduceMotion
            )
            RingCanvas(frame: frame)
        }
        .accessibilityHidden(true)
    }
}

struct RingCanvas: View {
    let frame: RingFrame

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(.white)
                .colorEffect(
                    ShaderLibrary.bundle(.module).soriRing(
                        .float2(geometry.size),
                        .float(frame.drift),
                        .float(frame.flow),
                        .float(frame.voice.level),
                        .float3(frame.voice.low, frame.voice.mid, frame.voice.high),
                        .float(frame.vitality),
                        .float(frame.focus),
                        .float(colorScheme == .dark ? 1 : 0)
                    )
                )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
