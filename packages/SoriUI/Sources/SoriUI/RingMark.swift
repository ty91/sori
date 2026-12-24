import SwiftUI

public struct RingMark: Shape {
    public enum Strand: Sendable {
        case leading
        case trailing
    }

    private let strand: Strand
    private let swell: Double

    public init(_ strand: Strand, swell: Double) {
        self.strand = strand
        self.swell = swell
    }

    public func path(in rect: CGRect) -> Path {
        let direction = strand == .leading ? 1.0 : -1.0
        let base = min(rect.width, rect.height) / 2 / (1 + swell)
        let steps = 180
        var path = Path()
        for step in 0..<steps {
            let angle = Double(step) / Double(steps) * 2 * .pi
            let radius = base * (1 + direction * swell * sin(angle * 3 + 0.4))
            let point = CGPoint(x: rect.midX + cos(angle) * radius, y: rect.midY + sin(angle) * radius)
            step == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}
