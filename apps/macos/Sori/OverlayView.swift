import SwiftUI

struct OverlayView: View {
    let controller: DictationController

    private static let maxTranscriptHeight: CGFloat = 95

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 12) {
                indicator
                    .frame(width: 22, height: 22)
                if let message {
                    Text(message)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if !controller.transcript.isEmpty {
                    transcript
                }
            }
            .font(.system(size: 15))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20).strokeBorder(.separator)
            }
            .fixedSize(horizontal: controller.transcript.isEmpty && message == nil, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(12)
    }

    private var message: String? {
        if case .failed(let failure) = controller.phase { failure.message } else { nil }
    }

    private var transcript: some View {
        Text("\(Text(controller.transcript.finalText))\(Text(controller.transcript.provisionalText).foregroundStyle(.secondary))")
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, maxHeight: Self.maxTranscriptHeight, alignment: .bottomLeading)
            .clipped()
    }

    @ViewBuilder
    private var indicator: some View {
        switch controller.phase {
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        case .finishing, .reconnecting:
            ProgressView().controlSize(.small)
        case .idle, .listening:
            Circle()
                .fill(.red)
                .scaleEffect(0.4 + controller.level * 0.6)
                .animation(.easeOut(duration: 0.12), value: controller.level)
        }
    }
}
