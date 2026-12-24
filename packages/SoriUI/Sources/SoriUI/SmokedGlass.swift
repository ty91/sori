import SwiftUI

public struct SmokedGlass: View {
    private let cornerRadius: CGFloat
    private let lightCenter: CGPoint
    private let warmth: Double

    public init(cornerRadius: CGFloat, lightCenter: CGPoint, warmth: Double = 1) {
        self.cornerRadius = cornerRadius
        self.lightCenter = lightCenter
        self.warmth = warmth
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        GeometryReader { geometry in
            let center = UnitPoint(
                x: lightCenter.x / max(geometry.size.width, 1),
                y: lightCenter.y / max(geometry.size.height, 1)
            )
            shape
                .fill(.ultraThinMaterial)
                .overlay { shape.fill(Color(red: 0.055, green: 0.043, blue: 0.050).opacity(0.80)) }
                .overlay {
                    shape.fill(
                        RadialGradient(
                            colors: [Color(red: 1, green: 0.32, blue: 0.24).opacity(0.17 * warmth), .clear],
                            center: center,
                            startRadius: 0,
                            endRadius: 130
                        )
                    )
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.75
                    )
                }
                .overlay {
                    shape.strokeBorder(
                        RadialGradient(
                            colors: [Color(red: 1, green: 0.55, blue: 0.40).opacity(0.62 * warmth), .clear],
                            center: center,
                            startRadius: 18,
                            endRadius: 150
                        ),
                        lineWidth: 0.75
                    )
                }
        }
        .shadow(color: .black.opacity(0.32), radius: 22, y: 10)
        .environment(\.colorScheme, .dark)
    }
}
