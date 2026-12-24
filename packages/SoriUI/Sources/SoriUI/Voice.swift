public struct Voice: Equatable, Sendable {
    public var level: Double
    public var low: Double
    public var mid: Double
    public var high: Double

    public static let silence = Voice(level: 0, low: 0, mid: 0, high: 0)

    public init(level: Double, low: Double, mid: Double, high: Double) {
        self.level = level
        self.low = low
        self.mid = mid
        self.high = high
    }
}
