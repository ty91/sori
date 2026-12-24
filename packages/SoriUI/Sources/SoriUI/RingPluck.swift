import CoreGraphics
import Foundation

@MainActor
public final class RingPluck {
    private var energy = 0.0
    private var lastTime = 0.0
    private var lastPoint: CGPoint?

    public init() {}

    public func strum(at point: CGPoint) {
        settle()
        if let lastPoint {
            energy = min(energy + hypot(point.x - lastPoint.x, point.y - lastPoint.y) * 0.006, 1)
        }
        lastPoint = point
    }

    public func release() {
        lastPoint = nil
    }

    public func burst(_ strength: Double = 1) {
        settle()
        energy = max(energy, strength)
    }

    public var voice: Voice {
        settle()
        return Voice(level: energy * 0.55, low: energy * 0.5, mid: energy * 0.42, high: max(energy - 0.45, 0) * 0.6)
    }

    private func settle(now: TimeInterval = Date.timeIntervalSinceReferenceDate) {
        energy *= exp(-min(now - lastTime, 10) * 3.2)
        lastTime = now
    }
}
