import Foundation

enum AudioLevel {
    static func normalized(_ audio: Data) -> Double {
        let sum = audio.withUnsafeBytes { bytes in
            bytes.bindMemory(to: Int16.self).reduce(0.0) { total, sample in
                let value = Double(Int16(littleEndian: sample)) / Double(Int16.max)
                return total + value * value
            }
        }
        let count = max(audio.count / 2, 1)
        let decibels = 10 * log10(max(sum / Double(count), 1e-10))
        return min(max((decibels + 55) / 45, 0), 1)
    }
}
