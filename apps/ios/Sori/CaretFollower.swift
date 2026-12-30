import UIKit

@MainActor
final class CaretFollower: NSObject {
    private static let margin: CGFloat = 56

    private weak var textView: UITextView?

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(follow), name: UITextView.textDidBeginEditingNotification, object: nil)
        center.addObserver(self, selector: #selector(follow), name: UITextView.textDidChangeNotification, object: nil)
        center.addObserver(self, selector: #selector(revealCaret), name: UIResponder.keyboardDidShowNotification, object: nil)
        center.addObserver(self, selector: #selector(revealCaret), name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
    }

    @objc private func follow(_ notification: Notification) {
        textView = notification.object as? UITextView
        revealCaret()
    }

    @objc private func revealCaret() {
        DispatchQueue.main.async { [weak self] in self?.scrollToCaret() }
    }

    private func scrollToCaret() {
        guard let textView, textView.isFirstResponder, let selection = textView.selectedTextRange else { return }
        var ancestor = textView.superview
        while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
        guard let scrollView = ancestor as? UIScrollView else { return }
        scrollView.layoutIfNeeded()
        let caret = textView.caretRect(for: selection.end)
        guard !caret.isNull, !caret.isInfinite else { return }
        let target = textView.convert(caret, to: scrollView).insetBy(dx: 0, dy: -Self.margin)
        scrollView.scrollRectToVisible(target, animated: true)
    }
}
