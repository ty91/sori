import SoriCore
import SoriUI
import SwiftUI

struct TermsField: View {
    @Binding var terms: [String]

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView {
            FlowLayout(spacing: 7) {
                ForEach(terms, id: \.self) { term in
                    TermChip(term: term) { terms.removeAll { $0 == term } }
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.soriTeal)
                    TextField("추가", text: $draft)
                        .textFieldStyle(.plain)
                        .focused($isFocused)
                        .onSubmit(add)
                        .accessibilityLabel("용어 추가")
                }
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 11)
                .frame(width: isFocused || !draft.isEmpty ? 150 : 66, height: 28)
                .overlay {
                    Capsule().strokeBorder(Color.soriTeal.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: isFocused ? [] : [3, 3]))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: 63)
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
        .animation(.spring(response: 0.34, dampingFraction: 0.68), value: terms)
        .animation(.spring(response: 0.34, dampingFraction: 0.72), value: isFocused)
    }

    private func add() {
        terms = Preferences.parseTerms((terms + draft.split(separator: ",").map(String.init)).joined(separator: "\n"))
        draft = ""
        isFocused = true
    }
}

private struct TermChip: View {
    let term: String
    let remove: () -> Void

    @State private var isHovering = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: remove) {
            HStack(spacing: 5) {
                Text(term).lineLimit(1)
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .opacity(isHovering ? 0.9 : 0.35)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.soriInk(colorScheme))
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(Color.soriTeal.opacity(isHovering ? 0.26 : 0.15), in: .capsule)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityLabel("\(term) 삭제")
    }
}

private struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let origins = arrange(subviews, width: width)
        let height = zip(origins, subviews).map { $0.y + $1.sizeThatFits(.init(width: width, height: nil)).height }.max() ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (origin, subview) in zip(arrange(subviews, width: bounds.width), subviews) {
            subview.place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: .init(width: bounds.width, height: nil)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGPoint] {
        var cursor = CGPoint.zero
        var rowHeight: CGFloat = 0
        return subviews.map { subview in
            let size = subview.sizeThatFits(.init(width: width, height: nil))
            if cursor.x > 0, cursor.x + size.width > width {
                cursor = CGPoint(x: 0, y: cursor.y + rowHeight + spacing)
                rowHeight = 0
            }
            defer {
                cursor.x += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
            return cursor
        }
    }
}
