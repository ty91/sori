import Foundation
import Testing
@testable import SoriCore

struct KeyTapTests {
    private static let command: UInt16 = 55
    private static let space: UInt16 = 49
    private static let function: UInt16 = 63
    private static let letterD: UInt16 = 2

    @Test(arguments: [command, letterD])
    func startsOnSecondPress(key: UInt16) {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: key, count: 2))
        #expect(detector.press(key, isAlone: true, at: 1.00) == [])
        #expect(detector.release(key, at: 1.08) == [])
        #expect(detector.press(key, isAlone: true, at: 1.20) == [.began])
        #expect(detector.release(key, at: 1.28) == [.ended])
        #expect(detector.press(key, isAlone: true, at: 1.40) == [])
    }

    @Test func ignoresRepeatedInputSourceSwitching() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.command, count: 2))
        for start in stride(from: 1.0, to: 3.0, by: 0.2) {
            #expect(detector.press(Self.command, isAlone: true, at: start) == [])
            #expect(detector.press(Self.space, isAlone: false, at: start + 0.04) == [])
            #expect(detector.release(Self.space, at: start + 0.08) == [])
            #expect(detector.release(Self.command, at: start + 0.10) == [])
        }
    }

    @Test func ignoresSlowTaps() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.command, count: 2))
        _ = detector.press(Self.command, isAlone: true, at: 1)
        _ = detector.release(Self.command, at: 1.1)
        #expect(detector.press(Self.command, isAlone: true, at: 1.6) == [])
    }

    @Test func ignoresLongFirstPress() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.command, count: 2))
        _ = detector.press(Self.command, isAlone: true, at: 1)
        _ = detector.release(Self.command, at: 1.6)
        #expect(detector.press(Self.command, isAlone: true, at: 1.7) == [])
    }

    @Test func cancelsWhenSecondPressBecomesAnotherShortcut() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.command, count: 2))
        _ = detector.press(Self.command, isAlone: true, at: 1)
        _ = detector.release(Self.command, at: 1.1)
        #expect(detector.press(Self.command, isAlone: true, at: 1.2) == [.began])
        #expect(detector.press(Self.space, isAlone: false, at: 1.3) == [.cancelled])
        #expect(detector.release(Self.command, at: 1.4) == [])
    }

    @Test func keepsHoldingThroughLateInterruption() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.command, count: 2))
        _ = detector.press(Self.command, isAlone: true, at: 1)
        _ = detector.release(Self.command, at: 1.1)
        _ = detector.press(Self.command, isAlone: true, at: 1.2)
        #expect(detector.interrupt(at: 3) == [])
        #expect(detector.release(Self.command, at: 4) == [.ended])
    }

    @Test func singleTapStartsOnRelease() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.function, count: 1))
        #expect(detector.press(Self.function, isAlone: true, at: 1) == [])
        #expect(detector.release(Self.function, at: 1.1) == [.began, .ended])
    }

    @Test func singleHoldStartsAfterDelay() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.function, count: 1))
        _ = detector.press(Self.function, isAlone: true, at: 1)
        #expect(detector.advance(to: 1.1) == [])
        #expect(detector.advance(to: 1.2) == [.began])
        #expect(detector.release(Self.function, at: 3) == [.ended])
    }

    @Test func singleTapIgnoresCombination() {
        var detector = KeyTapDetector(tap: KeyTap(keyCode: Self.function, count: 1))
        _ = detector.press(Self.function, isAlone: true, at: 1)
        #expect(detector.press(51, isAlone: false, at: 1.05) == [])
        #expect(detector.advance(to: 2) == [])
        #expect(detector.release(Self.function, at: 1.1) == [])
    }

    @Test func preferencesRememberTriggerAndSubmission() throws {
        let name = "sori.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults: defaults)
        #expect(!preferences.shortcutSubmits)
        preferences.shortcutSubmits = true
        #expect(preferences.shortcutSubmits)
        #expect(preferences.keyTap == nil)
        #expect(!preferences.hasChosenKeyTap)
        preferences.keyTap = .doubleCommand
        #expect(preferences.keyTap == KeyTap(keyCode: Self.command, count: 2))
        preferences.keyTap = nil
        #expect(preferences.keyTap == nil)
        #expect(preferences.hasChosenKeyTap)
    }
}
