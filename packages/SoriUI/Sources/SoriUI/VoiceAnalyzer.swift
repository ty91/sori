import Accelerate
import Foundation

public final class VoiceAnalyzer {
    private static let length = 512
    private static let sampleRate = 16_000.0
    private static let bands = (low: 80.0..<350.0, mid: 350.0..<1500.0, high: 1500.0..<6000.0)

    private let transform = vDSP.FFT(log2n: 9, radix: .radix2, ofType: DSPSplitComplex.self)!
    private let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: 512, isHalfWindow: false)
    private var samples = [Float](repeating: 0, count: 512)

    public init() {}

    public func analyze(_ audio: Data) -> Voice {
        let incoming = audio.withUnsafeBytes { bytes in
            bytes.bindMemory(to: Int16.self).suffix(Self.length).map { Float(Int16(littleEndian: $0)) / Float(Int16.max) }
        }
        guard !incoming.isEmpty else { return .silence }
        samples.removeFirst(incoming.count)
        samples.append(contentsOf: incoming)

        let power = spectrum()
        return Voice(
            level: Self.scale(Double(vDSP.meanSquare(samples)), floor: -52, ceiling: -14),
            low: Self.scale(Self.energy(power, Self.bands.low), floor: -56, ceiling: -18),
            mid: Self.scale(Self.energy(power, Self.bands.mid), floor: -58, ceiling: -20),
            high: Self.scale(Self.energy(power, Self.bands.high), floor: -64, ceiling: -28)
        )
    }

    private func spectrum() -> [Float] {
        let windowed = vDSP.multiply(samples, window)
        let half = Self.length / 2
        var real = [Float](repeating: 0, count: half)
        var imaginary = [Float](repeating: 0, count: half)
        var power = [Float](repeating: 0, count: half)
        real.withUnsafeMutableBufferPointer { real in
            imaginary.withUnsafeMutableBufferPointer { imaginary in
                var split = DSPSplitComplex(realp: real.baseAddress!, imagp: imaginary.baseAddress!)
                windowed.withUnsafeBytes { bytes in
                    vDSP_ctoz(bytes.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                }
                transform.forward(input: split, output: &split)
                split.imagp[0] = 0
                vDSP.squareMagnitudes(split, result: &power)
            }
        }
        return power
    }

    private static func energy(_ power: [Float], _ range: Range<Double>) -> Double {
        let width = sampleRate / Double(length)
        let bins = Int(range.lowerBound / width)..<Int(range.upperBound / width)
        return Double(vDSP.sum(power[bins])) / Double(length * length)
    }

    private static func scale(_ power: Double, floor: Double, ceiling: Double) -> Double {
        let decibels = 10 * log10(max(power, 1e-12))
        return min(max((decibels - floor) / (ceiling - floor), 0), 1)
    }
}
