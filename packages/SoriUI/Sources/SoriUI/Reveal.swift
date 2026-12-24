import Foundation

struct Reveal: Equatable {
    struct Glyph: Equatable {
        let character: Character
        let bornAt: TimeInterval
        var settledAt: TimeInterval
    }

    struct Run: Equatable {
        var text: String
        let bornAt: TimeInterval
        let settledAt: TimeInterval
    }

    static let duration = 0.55
    private static let stagger = 0.022
    private static let maxDelay = 0.3

    private(set) var glyphs: [Glyph] = []

    mutating func update(finalText: String, provisionalText: String, at now: TimeInterval) {
        let characters = Array(finalText + provisionalText)
        let finalCount = finalText.count
        let limit = min(characters.count, glyphs.count)
        var prefix = 0
        while prefix < limit, characters[prefix] == glyphs[prefix].character { prefix += 1 }
        var suffix = 0
        while suffix < limit - prefix,
              characters[characters.count - 1 - suffix] == glyphs[glyphs.count - 1 - suffix].character { suffix += 1 }

        let kept = glyphs.count - suffix
        let changedEnd = characters.count - suffix
        var updated = Array(glyphs[..<prefix])
        updated.reserveCapacity(characters.count)
        for index in prefix..<changedEnd {
            let delay = min(Double(index - prefix) * Self.stagger, Self.maxDelay)
            updated.append(Glyph(character: characters[index], bornAt: now + delay, settledAt: .infinity))
        }
        updated.append(contentsOf: glyphs[kept...])
        for index in updated.indices {
            if index < finalCount {
                if updated[index].settledAt == .infinity { updated[index].settledAt = max(now, updated[index].bornAt) }
            } else {
                updated[index].settledAt = .infinity
            }
        }
        glyphs = updated
    }

    func runs(at now: TimeInterval) -> [Run] {
        var runs: [Run] = []
        for glyph in glyphs {
            let bornAt = now - glyph.bornAt > Self.duration ? -.infinity : glyph.bornAt
            let settledAt = now - glyph.settledAt > Self.duration ? -.infinity : glyph.settledAt
            if let last = runs.last, last.bornAt == bornAt, last.settledAt == settledAt {
                runs[runs.count - 1].text.append(glyph.character)
            } else {
                runs.append(Run(text: String(glyph.character), bornAt: bornAt, settledAt: settledAt))
            }
        }
        return runs
    }
}
