import ServiceManagement
import SoriCore
import SoriUI
import SwiftUI

struct SettingsView: View {
    let controller: DictationController

    @State private var pluck = RingPluck()
    @State private var hasArrived = false
    @State private var terms: [String] = []
    @State private var microphoneID: String?
    @State private var microphones: [Microphone] = []
    @State private var shortcutSubmits = false
    @State private var polishesText = false
    @State private var opensAtLogin = false
    @State private var canPaste = TextInserter.isAllowed
    @State private var errorMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 14) {
            ShortcutRing(controller: controller, pluck: pluck)
                .scaleEffect(hasArrived ? 1 : 0.5)
                .opacity(hasArrived ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.55), value: hasArrived)
                .padding(.top, -14)
                .padding(.bottom, -24)
            if !canPaste {
                permissionButton
            }
            devices.modifier(Arrival(hasArrived: hasArrived, order: 1))
            vocabulary.modifier(Arrival(hasArrived: hasArrived, order: 2))
            polishing.modifier(Arrival(hasArrived: hasArrived, order: 3))
            account.modifier(Arrival(hasArrived: hasArrived, order: 4))
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(Color.soriInk(colorScheme))
        .tint(.soriTeal)
        .padding([.horizontal, .bottom], 22)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .background { Aurora().ignoresSafeArea() }
        .onAppear(perform: load)
        .onChange(of: terms) { controller.preferences.terms = terms }
        .onChange(of: microphoneID) { controller.preferences.microphoneID = microphoneID }
        .onChange(of: shortcutSubmits) { controller.preferences.shortcutSubmits = shortcutSubmits }
        .onChange(of: polishesText) { controller.preferences.polishesText = polishesText }
        .onChange(of: opensAtLogin) { updateLoginItem() }
        .task { await watchPermission() }
        .alert(errorMessage ?? "", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {}
    }

    private var permissionButton: some View {
        Button(action: PermissionGuide.shared.start) {
            Label("손쉬운 사용 권한 허용", systemImage: "hand.tap.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    LinearGradient(colors: [.soriTeal, Color(red: 0.10, green: 0.55, blue: 0.95)], startPoint: .leading, endPoint: .trailing),
                    in: .capsule
                )
        }
        .buttonStyle(.plain)
    }

    private var devices: some View {
        SettingsCard {
            HStack {
                SettingsLabel("마이크", symbol: "mic.fill")
                Spacer()
                Picker("마이크", selection: $microphoneID) {
                    Text("시스템 기본값").tag(String?.none)
                    ForEach(microphones) { microphone in
                        Text(microphone.name).tag(Optional(microphone.id))
                    }
                }
                .labelsHidden()
                .buttonStyle(.borderless)
                .fixedSize()
            }
            .frame(height: 30)
            HStack {
                SettingsLabel("단축키로 끝내면", symbol: "return")
                Spacer()
                Picker("단축키로 끝내면", selection: $shortcutSubmits) {
                    Text("입력만").tag(false)
                    Text("엔터까지").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }
            .frame(height: 30)
            HStack {
                SettingsLabel("로그인 시 열기", symbol: "power")
                Spacer()
                Toggle("로그인 시 열기", isOn: $opensAtLogin)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .frame(height: 30)
        }
    }

    private var vocabulary: some View {
        SettingsCard {
            SettingsLabel("용어", symbol: "character.book.closed.fill")
            TermsField(terms: $terms)
        }
    }

    private var polishing: some View {
        SettingsCard {
            HStack {
                SettingsLabel("Claude Haiku로 다듬기", symbol: "wand.and.sparkles")
                Spacer()
                Toggle("Claude Haiku로 다듬기", isOn: $polishesText)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .frame(height: 30)
            if polishesText {
                APIKeyRow(title: "Claude API 키", store: controller.claudeKeyStore, onSave: { pluck.burst() }, onFailure: showKeyError)
            }
        }
    }

    private var account: some View {
        SettingsCard {
            APIKeyRow(title: "Soniox API 키", store: controller.keyStore, onSave: { pluck.burst() }, onFailure: showKeyError)
        }
    }

    private func load() {
        terms = controller.preferences.terms
        microphones = Microphone.available
        microphoneID = controller.preferences.microphoneID.flatMap { id in
            microphones.contains { $0.id == id } ? id : nil
        }
        shortcutSubmits = controller.preferences.shortcutSubmits
        polishesText = controller.preferences.polishesText
        opensAtLogin = SMAppService.mainApp.status == .enabled
        hasArrived = true
        pluck.burst()
    }

    private func showKeyError() {
        errorMessage = "API 키를 저장하지 못했습니다"
    }

    private func updateLoginItem() {
        let isEnabled = SMAppService.mainApp.status == .enabled
        guard opensAtLogin != isEnabled else { return }
        do {
            if opensAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            opensAtLogin = isEnabled
            errorMessage = "로그인 항목을 바꾸지 못했습니다"
        }
    }

    private func watchPermission() async {
        while !Task.isCancelled {
            canPaste = TextInserter.isAllowed
            try? await Task.sleep(for: .seconds(1))
        }
    }
}

private struct APIKeyRow: View {
    let title: LocalizedStringKey
    let store: APIKeyStore
    let onSave: () -> Void
    let onFailure: () -> Void

    @State private var key = ""
    @State private var savedKey = ""

    var body: some View {
        HStack(spacing: 10) {
            SettingsLabel(title, symbol: "key.fill")
            SecureField(title, text: $key, prompt: Text(verbatim: ""))
                .textFieldStyle(.plain)
                .onSubmit(save)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Color.soriTeal.opacity(0.10), in: .capsule)
            if key != savedKey {
                Button("저장", action: save)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            } else if !savedKey.isEmpty {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.soriTeal)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("저장됨")
            }
        }
        .frame(height: 32)
        .animation(.spring(response: 0.34, dampingFraction: 0.6), value: key == savedKey)
        .onAppear(perform: load)
    }

    private func load() {
        savedKey = (try? store.load()) ?? ""
        key = savedKey
    }

    private func save() {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if value.isEmpty {
                try store.delete()
            } else {
                try store.save(value)
            }
            key = value
            savedKey = value
            onSave()
        } catch {
            onFailure()
        }
    }
}

private struct Arrival: ViewModifier {
    let hasArrived: Bool
    let order: Int

    func body(content: Content) -> some View {
        content
            .offset(y: hasArrived ? 0 : 26)
            .opacity(hasArrived ? 1 : 0)
            .animation(.spring(response: 0.5, dampingFraction: 0.72).delay(Double(order) * 0.06), value: hasArrived)
    }
}

private struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape
                    .fill(.white.opacity(colorScheme == .dark ? 0.07 : 0.62))
                    .shadow(color: Color(red: 0, green: 0.30, blue: 0.42).opacity(0.10), radius: 14, y: 6)
            }
            .overlay { shape.strokeBorder(.white.opacity(colorScheme == .dark ? 0.12 : 0.9), lineWidth: 1) }
    }
}

private struct SettingsLabel: View {
    let title: LocalizedStringKey
    let symbol: String

    init(_ title: LocalizedStringKey, symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.soriTeal)
                .frame(width: 20)
            Text(title)
        }
        .fixedSize()
    }
}
