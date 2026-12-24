import AppKit
import SoriUI
import SwiftUI

@MainActor
enum MenuBarIcon {
    private static let size = NSSize(width: 18, height: 18)
    private static let idle = render { context, rect in
        stroke(in: context, rect: rect, swell: 0.14, width: 1.2)
    }
    private static let active = render { context, rect in
        let band = CGMutablePath()
        band.addPath(RingMark(.leading, swell: 0.18).path(in: rect).cgPath)
        band.addPath(RingMark(.trailing, swell: 0.18).path(in: rect).cgPath)
        context.addPath(band)
        context.fillPath(using: .evenOdd)
        stroke(in: context, rect: rect, swell: 0.18, width: 1.2)
    }
    private static let failed = render { context, rect in
        stroke(in: context, rect: rect, swell: 0.14, width: 1.2)
        context.fill(CGRect(x: rect.midX - 0.75, y: rect.midY - 0.5, width: 1.5, height: 4))
        context.fillEllipse(in: CGRect(x: rect.midX - 0.9, y: rect.midY - 3.4, width: 1.8, height: 1.8))
    }

    static func image(for phase: DictationPhase) -> NSImage {
        switch phase {
        case .idle: idle
        case .listening, .reconnecting, .finishing: active
        case .failed: failed
        }
    }

    private static func render(_ draw: @escaping (CGContext, CGRect) -> Void) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(context, rect.insetBy(dx: 1.4, dy: 1.4))
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func stroke(in context: CGContext, rect: CGRect, swell: Double, width: CGFloat) {
        context.setLineWidth(width)
        for strand in [RingMark.Strand.leading, .trailing] {
            context.addPath(RingMark(strand, swell: swell).path(in: rect).cgPath)
            context.strokePath()
        }
    }
}
