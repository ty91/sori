import SoriUI
import SwiftUI

struct KeyActions {
    let nextKeyboard: () -> Void
    let space: () -> Void
    let delete: () -> Void
    let enter: () -> Void
}

@MainActor
@Observable
final class KeyboardLayout {
    var showsNextKeyboard = false
}

struct KeyboardView: View {
    static let height: CGFloat = 268

    let controller: DictationController
    let layout: KeyboardLayout
    let keys: KeyActions

    @Environment(\.colorScheme) private var colorScheme

    private static let wordsHeight: CGFloat = 56
    private static let spacing: CGFloat = 6
    private static let ringInset = (wordsHeight + spacing) / 2

    var body: some View {
        VStack(spacing: Self.spacing) {
            ZStack(alignment: .top) {
                ring
                words
            }
            HStack(spacing: 6) {
                if layout.showsNextKeyboard {
                    key("globe", label: "다음 키보드", action: keys.nextKeyboard).frame(width: 52)
                }
                key("space", label: "스페이스", action: keys.space)
                key("delete.left", label: "지우기", action: keys.delete)
                    .buttonRepeatBehavior(.enabled)
                    .frame(width: 64)
                key("return", label: "엔터", action: keys.enter).frame(width: 64)
            }
            .frame(height: 46)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .foregroundStyle(Color.soriInk(colorScheme))
    }

    private var showsWords: Bool {
        if case .failed = controller.phase { return true }
        return !controller.transcript.isEmpty
    }

    private var ring: some View {
        Button(action: controller.toggle) {
            RingView(mood: controller.phase.mood) { controller.voice }
                .frame(maxHeight: .infinity)
                .background(.white.opacity(0.01), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(RingButtonStyle())
        .accessibilityLabel(controller.phase.isActive ? "받아쓰기 끝내기" : "받아쓰기 시작")
        .frame(maxWidth: .infinity)
        .padding(.vertical, Self.ringInset)
        .offset(y: showsWords ? Self.ringInset : 0)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: showsWords)
    }

    private var words: some View {
        Group {
            if case .failed(let failure) = controller.phase {
                RevealText(finalText: failure.message)
            } else {
                RevealText(
                    finalText: controller.transcript.finalText,
                    provisionalText: controller.transcript.provisionalText
                )
            }
        }
        .font(.system(size: 16, weight: .medium))
        .lineSpacing(4)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .frame(height: Self.wordsHeight, alignment: .bottom)
        .clipped()
        .padding(.horizontal, 14)
        .allowsHitTesting(false)
    }

    private func key(_ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(KeyStyle())
        .accessibilityLabel(label)
    }
}

private struct RingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

private struct KeyStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let fill = colorScheme == .dark ? 0.14 : 0.72
        configuration.label
            .background(.white.opacity(configuration.isPressed ? fill * 0.5 : fill), in: .rect(cornerRadius: 12, style: .continuous))
            .contentShape(.rect)
    }
}
