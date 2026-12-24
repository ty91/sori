import SwiftUI

public struct RevealText: View {
    private let finalText: String
    private let provisionalText: String

    @State private var reveal = Reveal()
    @State private var content = Text(verbatim: "")
    @State private var isAnimating = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(finalText: String, provisionalText: String = "") {
        self.finalText = finalText
        self.provisionalText = provisionalText
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !isAnimating)) { context in
            content.textRenderer(
                RevealRenderer(now: context.date.timeIntervalSinceReferenceDate, isCalm: reduceMotion)
            )
        }
        .accessibilityElement()
        .accessibilityLabel(finalText + provisionalText)
        .task(id: [finalText, provisionalText]) { await update() }
    }

    private func update() async {
        let now = Date.now.timeIntervalSinceReferenceDate
        reveal.update(finalText: finalText, provisionalText: provisionalText, at: now)
        content = reveal.runs(at: now).reduce(Text(verbatim: "")) { text, run in
            let piece = Text(verbatim: run.text).customAttribute(RevealAttribute(bornAt: run.bornAt, settledAt: run.settledAt))
            return Text("\(text)\(piece)")
        }
        isAnimating = true
        try? await Task.sleep(for: .seconds(Reveal.duration * 2))
        guard !Task.isCancelled else { return }
        isAnimating = false
    }
}

private struct RevealAttribute: TextAttribute {
    let bornAt: TimeInterval
    let settledAt: TimeInterval
}

private struct RevealRenderer: TextRenderer {
    let now: TimeInterval
    let isCalm: Bool

    var displayPadding: EdgeInsets { EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                let attribute = run[RevealAttribute.self]
                let birth = progress(since: attribute?.bornAt ?? -.infinity)
                guard birth > 0 else { continue }
                let settled = progress(since: attribute?.settledAt ?? -.infinity)
                var copy = context
                copy.opacity = birth * (0.58 + 0.42 * settled)
                if birth < 1, !isCalm {
                    copy.addFilter(.blur(radius: (1 - birth) * 7))
                    copy.translateBy(x: 0, y: (1 - birth) * 5)
                }
                copy.draw(run)
            }
        }
    }

    private func progress(since start: TimeInterval) -> Double {
        let linear = min(max((now - start) / Reveal.duration, 0), 1)
        return 1 - pow(1 - linear, 3)
    }
}
