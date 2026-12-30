import AVFAudio
import SoriCore
import SoriUI
import SwiftUI

struct SettingsView: View {
    @State private var pluck = RingPluck()
    @State private var permission = AVAudioApplication.shared.recordPermission
    @State private var key = ""
    @State private var hasKey = false
    @State private var isEditingKey = false
    @State private var terms = ""
    @State private var keyFailed = false
    @State private var caret = CaretFollower()
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            Section {
                RingView { pluck.voice }
                    .frame(maxWidth: .infinity)
                    .frame(height: 180)
                    .onTapGesture { pluck.burst() }
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("마이크") {
                    if permission == .granted {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.soriTeal)
                            .accessibilityLabel("허용됨")
                    } else {
                        Button("허용", action: allowMicrophone)
                    }
                }
                Button("키보드 설정", action: openSettings)
                LabeledContent("Soniox API 키") {
                    HStack(spacing: 12) {
                        if hasKey {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.soriTeal)
                                .accessibilityLabel("저장됨")
                        }
                        Button(hasKey ? "변경" : "입력") { isEditingKey = true }
                    }
                }
            }

            Section("용어") {
                TextField("용어", text: $terms, prompt: Text(verbatim: ""), axis: .vertical)
                    .lineLimit(3...)
                    .autocorrectionDisabled()
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { Aurora().ignoresSafeArea() }
        .tint(.soriTeal)
        .onAppear(perform: load)
        .onChange(of: terms) { SharedStore.preferences.terms = Preferences.parseTerms(terms) }
        .onChange(of: scenePhase) { permission = AVAudioApplication.shared.recordPermission }
        .alert("Soniox API 키", isPresented: $isEditingKey) {
            SecureField("Soniox API 키", text: $key, prompt: Text(verbatim: ""))
            Button("저장", action: saveKey)
            Button("취소", role: .cancel) { key = "" }
        }
        .alert("API 키를 저장하지 못했습니다", isPresented: $keyFailed) {}
    }

    private func load() {
        hasKey = (try? SharedStore.sonioxKey.load())?.isEmpty == false
        terms = SharedStore.preferences.terms.joined(separator: "\n")
        pluck.burst()
    }

    private func allowMicrophone() {
        guard permission == .undetermined else { return openSettings() }
        Task {
            _ = await AVAudioApplication.requestRecordPermission()
            permission = AVAudioApplication.shared.recordPermission
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    private func saveKey() {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        key = ""
        guard !value.isEmpty else { return }
        do {
            try SharedStore.sonioxKey.save(value)
            hasKey = true
            pluck.burst()
        } catch {
            keyFailed = true
        }
    }
}
