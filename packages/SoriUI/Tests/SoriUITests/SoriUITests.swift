import CoreGraphics
import Foundation
import Testing
@testable import SoriUI

struct RevealTests {
    @Test func keepsBirthOfUnchangedGlyphs() {
        var reveal = Reveal()
        reveal.update(finalText: "", provisionalText: "안녕", at: 10)
        reveal.update(finalText: "안녕", provisionalText: "하세", at: 20)
        #expect(reveal.glyphs.map(\.bornAt) == [10, 10.022, 20, 20.022])
        #expect(reveal.glyphs.map(\.settledAt) == [20, 20, .infinity, .infinity])
    }

    @Test func rebirthsOnlyRevisedMiddle() {
        var reveal = Reveal()
        reveal.update(finalText: "", provisionalText: "나는 가요", at: 1)
        let before = reveal.glyphs
        reveal.update(finalText: "", provisionalText: "나도 가요", at: 5)
        #expect(reveal.glyphs[0] == before[0])
        #expect(reveal.glyphs[1].bornAt == 5)
        #expect(Array(reveal.glyphs[2...]) == Array(before[2...]))
    }

    @Test func mergesFinishedGlyphsIntoOneRun() {
        var reveal = Reveal()
        reveal.update(finalText: "다 끝난 문장", provisionalText: "", at: 1)
        #expect(reveal.runs(at: 10) == [.init(text: "다 끝난 문장", bornAt: -.infinity, settledAt: -.infinity)])
    }

    @Test func clearsWhenTextIsRemoved() {
        var reveal = Reveal()
        reveal.update(finalText: "가", provisionalText: "나", at: 1)
        reveal.update(finalText: "", provisionalText: "", at: 2)
        #expect(reveal.glyphs.isEmpty)
    }
}

struct VoiceTests {
    private func tone(_ frequency: Double, amplitude: Double) -> Data {
        let samples = (0..<1600).map { Int16(sin(Double($0) / 16_000 * 2 * .pi * frequency) * amplitude * 32_767).littleEndian }
        return samples.withUnsafeBytes { Data($0) }
    }

    @Test func separatesBands() {
        let low = VoiceAnalyzer().analyze(tone(200, amplitude: 0.2))
        let high = VoiceAnalyzer().analyze(tone(3000, amplitude: 0.2))
        #expect(low.low > 0.5 && low.high < 0.2)
        #expect(high.high > 0.5 && high.low < 0.2)
    }

    @Test func hearsSilence() {
        #expect(VoiceAnalyzer().analyze(Data(count: 3200)) == .silence)
        #expect(VoiceAnalyzer().analyze(Data()) == .silence)
    }

    @Test func ringSpringsUpAndSettles() {
        var motion = RingMotion()
        let loud = Voice(level: 1, low: 1, mid: 1, high: 1)
        _ = motion.advance(to: 0, voice: loud, mood: .listening, isCalm: false)
        let risen = motion.advance(to: 0.1, voice: loud, mood: .listening, isCalm: false).voice.level
        #expect(risen > 0.6)
        for step in 2...20 {
            _ = motion.advance(to: Double(step) / 10, voice: .silence, mood: .listening, isCalm: false)
        }
        #expect(motion.frame.voice.level < 0.01)
        #expect(abs(motion.frame.voice.low) < 0.01)
    }

    @Test func calmRingNeverOvershoots() {
        var motion = RingMotion()
        let loud = Voice(level: 1, low: 1, mid: 1, high: 1)
        for step in 0...60 {
            let frame = motion.advance(to: Double(step) / 60, voice: loud, mood: .listening, isCalm: true)
            #expect(frame.voice.level <= 1.001)
            #expect(frame.voice.high == 0)
        }
    }
}

@MainActor
struct RingPluckTests {
    @Test func strumsWithMovementOnly() {
        let pluck = RingPluck()
        pluck.strum(at: CGPoint(x: 0, y: 0))
        #expect(pluck.voice.level == 0)
        pluck.strum(at: CGPoint(x: 80, y: 0))
        #expect(pluck.voice.level > 0.2)
    }

    @Test func forgetsPositionAfterRelease() {
        let pluck = RingPluck()
        pluck.strum(at: CGPoint(x: 0, y: 0))
        pluck.release()
        pluck.strum(at: CGPoint(x: 300, y: 0))
        #expect(pluck.voice.level == 0)
    }
}

struct RingMarkTests {
    @Test(arguments: [RingMark.Strand.leading, .trailing])
    func staysInsideItsFrame(strand: RingMark.Strand) {
        let rect = CGRect(x: 0, y: 0, width: 18, height: 18)
        #expect(rect.insetBy(dx: -0.01, dy: -0.01).contains(RingMark(strand, swell: 0.18).path(in: rect).boundingRect))
    }
}
