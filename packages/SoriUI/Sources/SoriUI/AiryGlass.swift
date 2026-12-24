import SwiftUI

public struct AiryGlass: View {
    private let cornerRadius: CGFloat
    private let lightCenter: CGPoint
    private let tint: Double

    @Environment(\.colorScheme) private var colorScheme

    public init(cornerRadius: CGFloat, lightCenter: CGPoint, tint: Double = 1) {
        self.cornerRadius = cornerRadius
        self.lightCenter = lightCenter
        self.tint = tint
    }

    private var isDark: Bool { colorScheme == .dark }
    private var base: Color { isDark ? Color(red: 0.045, green: 0.095, blue: 0.125).opacity(0.72) : .white.opacity(0.74) }
    private var wash: Color { Color(red: 0.10, green: 0.78, blue: 0.86).opacity((isDark ? 0.20 : 0.17) * tint) }
    private var rim: [Color] {
        isDark ? [.white.opacity(0.28), .white.opacity(0.07)] : [.white, Color(red: 0.10, green: 0.45, blue: 0.55).opacity(0.16)]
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
                .overlay { shape.fill(base) }
                .overlay { shape.fill(RadialGradient(colors: [wash, .clear], center: center, startRadius: 0, endRadius: 170)) }
                .overlay { shape.strokeBorder(LinearGradient(colors: rim, startPoint: .top, endPoint: .bottom), lineWidth: 0.75) }
        }
        .shadow(color: Color(red: 0, green: 0.16, blue: 0.22).opacity(isDark ? 0.34 : 0.18), radius: 20, y: 9)
    }
}

public extension Color {
    static let soriTeal = Color(red: 0.02, green: 0.66, blue: 0.68)

    static func soriInk(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : Color(red: 0.05, green: 0.14, blue: 0.19)
    }
}
