import SoriUI
import SwiftUI

@MainActor
@Observable
final class OverlayStage {
    var isPresented = false
}

struct OverlayView: View {
    let controller: DictationController
    let stage: OverlayStage

    @State private var textSize = CGSize.zero
    @State private var textWidth: CGFloat = 0
    @State private var isVisible = false
    @State private var isOpen = false
    @State private var areWordsVisible = false
    @Environment(\.colorScheme) private var colorScheme

    static let bottomPadding: CGFloat = 64

    private static let slot: CGFloat = 62
    private static let closedSize: CGFloat = 84
    private static let openRingScale: CGFloat = 0.76
    private static let maxTextWidth: CGFloat = 468
    private static let maxTextHeight: CGFloat = 96
    private static let singleLineLimit: CGFloat = 32
    private static let textInsets = EdgeInsets(top: 20, leading: 4, bottom: 20, trailing: 26)
    private static let growth = Animation.spring(response: 0.42, dampingFraction: 0.76)

    var body: some View {
        ZStack(alignment: .topLeading) {
            AiryGlass(
                cornerRadius: isOpen ? Self.slot / 2 : Self.closedSize / 2,
                lightCenter: CGPoint(x: ringCenter, y: bodySize.height / 2),
                tint: controller.phase.mood.isBright ? 1 : 0
            )
            words
            ring
        }
        .frame(width: bodySize.width, height: bodySize.height)
        .scaleEffect(isVisible ? 1 : 0.2)
        .opacity(isVisible ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, Self.bottomPadding)
        .onChange(of: stage.isPresented, initial: true) { stage.isPresented ? enter() : leave() }
        .onChange(of: hasWords) { hasWords ? openIfReady() : close() }
    }

    private var message: String? {
        if case .failed(let failure) = controller.phase { failure.message } else { nil }
    }

    private var hasWords: Bool { message != nil || !controller.transcript.isEmpty }
    private var visibleTextHeight: CGFloat { min(textSize.height, Self.maxTextHeight) }
    private var isScrolled: Bool { textSize.height > Self.maxTextHeight }

    private var bodySize: CGSize {
        guard isOpen else { return CGSize(width: Self.closedSize, height: Self.closedSize) }
        return CGSize(
            width: Self.slot + Self.textInsets.leading + textWidth + Self.textInsets.trailing,
            height: max(Self.slot, visibleTextHeight + Self.textInsets.top + Self.textInsets.bottom)
        )
    }

    private var ringCenter: CGFloat { (isOpen ? Self.slot : Self.closedSize) / 2 }

    private var words: some View {
        Group {
            if let message {
                RevealText(finalText: message)
            } else {
                RevealText(
                    finalText: controller.transcript.finalText,
                    provisionalText: controller.transcript.provisionalText
                )
            }
        }
        .font(.system(size: 16, weight: .medium))
        .lineSpacing(5)
        .foregroundStyle(Color.soriInk(colorScheme))
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGSize.self, of: \.size) { measure($0) }
        .frame(width: Self.maxTextWidth, alignment: .topLeading)
        .offset(y: visibleTextHeight - textSize.height)
        .frame(width: Self.maxTextWidth, height: visibleTextHeight, alignment: .topLeading)
        .mask { textMask }
        .offset(x: Self.slot + Self.textInsets.leading, y: (bodySize.height - visibleTextHeight) / 2)
        .frame(width: bodySize.width, height: bodySize.height, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: Self.slot / 2, style: .continuous))
        .opacity(areWordsVisible ? 1 : 0)
        .blur(radius: areWordsVisible ? 0 : 6)
    }

    private var textMask: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(isScrolled ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 30)
            Color.black
        }
        .padding(.top, isScrolled ? 0 : -10)
        .padding([.horizontal, .bottom], -10)
    }

    private var ring: some View {
        RingView(mood: controller.phase.mood) { controller.voice }
            .frame(width: Self.closedSize, height: Self.closedSize)
            .scaleEffect(isOpen ? Self.openRingScale : 1)
            .position(x: ringCenter, y: bodySize.height / 2)
    }

    private func enter() {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.58)) { isVisible = true }
        openIfReady()
    }

    private func leave() {
        let wasOpen = isOpen
        close()
        withAnimation(.easeIn(duration: 0.22).delay(wasOpen ? 0.26 : 0)) { isVisible = false }
    }

    private func openIfReady() {
        guard stage.isPresented, hasWords, textSize.height > 0, !isOpen else { return }
        withAnimation(Self.growth) { isOpen = true }
        withAnimation(.easeOut(duration: 0.25)) { areWordsVisible = true }
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.10)) { areWordsVisible = false }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) { isOpen = false }
    }

    private func measure(_ size: CGSize) {
        let isWrapped = size.height > Self.singleLineLimit
        if isOpen {
            withAnimation(Self.growth) {
                textSize = size
                textWidth = isWrapped ? Self.maxTextWidth : max(textWidth, size.width)
            }
        } else {
            textSize = size
            textWidth = isWrapped ? Self.maxTextWidth : size.width
            openIfReady()
        }
    }
}
