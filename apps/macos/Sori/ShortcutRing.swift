import SoriUI
import SwiftUI

struct ShortcutRing: View {
    let controller: DictationController
    let pluck: RingPluck

    @State private var recorder: ShortcutRecorder
    @State private var isHovering = false
    @State private var isKeyHovering = false

    static let size: CGFloat = 316

    init(controller: DictationController, pluck: RingPluck) {
        self.controller = controller
        self.pluck = pluck
        _recorder = State(initialValue: ShortcutRecorder(trigger: controller.trigger))
    }

    var body: some View {
        ZStack {
            RingView(mood: mood) { [controller, pluck] in
                controller.phase.isActive ? controller.voice : pluck.voice
            }
            keycaps
        }
        .frame(width: Self.size, height: Self.size)
        .contentShape(.circle)
        .onContinuousHover { hover in
            switch hover {
            case .active(let point):
                isHovering = true
                pluck.strum(at: point)
            case .ended:
                isHovering = false
                pluck.release()
            }
        }
        .onChange(of: recorder.isRecording) { if !recorder.isRecording { pluck.burst() } }
        .onDisappear { recorder.stop() }
    }

    private var mood: RingMood {
        if recorder.isRecording { return .converging }
        return isHovering || controller.phase.isActive ? .listening : .resting
    }

    private var keycaps: some View {
        Button(action: recorder.start) {
            HStack(spacing: 7) {
                if recorder.keys.isEmpty {
                    Keycap { Image(systemName: recorder.isRecording ? "ellipsis" : "plus") }
                }
                ForEach(Array(recorder.keys.enumerated()), id: \.offset) { _, key in
                    Keycap { Text(key) }
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
            .scaleEffect(recorder.keys.count > 3 ? 3.2 / Double(recorder.keys.count) : 1)
            .scaleEffect(isKeyHovering ? 1.06 : 1)
        }
        .buttonStyle(PressedKeyStyle())
        .onHover { isKeyHovering = $0 }
        .keyframeAnimator(initialValue: 0.0, trigger: recorder.rejections) { view, offset in
            view.offset(x: offset)
        } keyframes: { _ in
            LinearKeyframe(-9, duration: 0.06)
            LinearKeyframe(8, duration: 0.08)
            LinearKeyframe(-5, duration: 0.08)
            SpringKeyframe(0, duration: 0.2)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: recorder.keys)
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: isKeyHovering)
        .accessibilityLabel("단축키")
        .accessibilityValue(recorder.keys.joined(separator: " "))
    }
}

private struct PressedKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

private struct Keycap<Label: View>: View {
    @ViewBuilder let label: Label
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        label
            .font(.system(size: 19, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.soriInk(colorScheme))
            .padding(.horizontal, 8)
            .frame(minWidth: 42, minHeight: 42)
            .background {
                shape
                    .fill(colorScheme == .dark ? Color.white.opacity(0.12) : .white)
                    .shadow(color: Color(red: 0, green: 0.35, blue: 0.45).opacity(0.22), radius: 7, y: 4)
            }
            .overlay { shape.strokeBorder(Color.soriTeal.opacity(0.22), lineWidth: 0.75) }
    }
}
