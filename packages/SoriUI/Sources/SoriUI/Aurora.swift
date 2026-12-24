import SwiftUI

public struct Aurora: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
            MeshGradient(width: 3, height: 3, points: points(at: time), colors: colorScheme == .dark ? Self.night : Self.day)
        }
        .accessibilityHidden(true)
    }

    private func points(at time: Double) -> [SIMD2<Float>] {
        func sway(_ speed: Double, _ phase: Double, _ reach: Double) -> Float { Float(sin(time * speed + phase) * reach) }
        return [
            [0, 0], [0.5 + sway(0.43, 0, 0.18), 0], [1, 0],
            [0, 0.42 + sway(0.37, 1, 0.12)], [0.5 + sway(0.51, 2, 0.22), 0.42 + sway(0.41, 4, 0.12)], [1, 0.46 + sway(0.33, 3, 0.14)],
            [0, 1], [0.5 + sway(0.39, 5, 0.2), 1], [1, 1],
        ]
    }

    private static let day = [
        Color(red: 0.74, green: 0.96, blue: 0.91), Color(red: 0.82, green: 0.97, blue: 0.99), Color(red: 0.72, green: 0.90, blue: 1.00),
        Color(red: 0.86, green: 0.98, blue: 0.97), Color(red: 0.99, green: 1.00, blue: 1.00), Color(red: 0.84, green: 0.90, blue: 1.00),
        Color(red: 0.76, green: 0.92, blue: 1.00), Color(red: 0.89, green: 0.97, blue: 0.99), Color(red: 0.76, green: 0.97, blue: 0.92),
    ]
    private static let night = [
        Color(red: 0.03, green: 0.20, blue: 0.22), Color(red: 0.03, green: 0.13, blue: 0.19), Color(red: 0.05, green: 0.17, blue: 0.30),
        Color(red: 0.03, green: 0.12, blue: 0.16), Color(red: 0.03, green: 0.07, blue: 0.11), Color(red: 0.05, green: 0.11, blue: 0.22),
        Color(red: 0.03, green: 0.14, blue: 0.24), Color(red: 0.03, green: 0.10, blue: 0.15), Color(red: 0.03, green: 0.19, blue: 0.20),
    ]
}
