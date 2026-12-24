import KeyboardShortcuts
import ServiceManagement
import SoriCore
import SoriUI
import SwiftUI

struct SettingsView: View {
    let controller: DictationController

    @State private var apiKey = ""
    @State private var savedKey = ""
    @State private var terms = ""
    @State private var microphoneID: String?
    @State private var microphones: [Microphone] = []
    @State private var opensAtLogin = false
    @State private var canPaste = TextInserter.isAllowed
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: -12) {
            OrbView(mood: controller.phase.isActive ? .listening : .resting) { controller.voice }
                .frame(width: 176, height: 176)
                .padding(.top, -8)
            form
        }
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear(perform: load)
        .onChange(of: terms) { controller.preferences.terms = Preferences.parseTerms(terms) }
        .onChange(of: microphoneID) { controller.preferences.microphoneID = microphoneID }
        .onChange(of: opensAtLogin) { updateLoginItem() }
        .task { await watchPermission() }
        .alert(errorMessage ?? "", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {}
    }

    private var form: some View {
        Form {
            Section {
                HStack {
                    SecureField("Soniox API 키", text: $apiKey)
                        .onSubmit(saveKey)
                    Button("저장", action: saveKey)
                        .disabled(apiKey == savedKey)
                }
            }
            Section {
                KeyboardShortcuts.Recorder("단축키", name: .dictate)
                Picker("마이크", selection: $microphoneID) {
                    Text("시스템 기본값").tag(String?.none)
                    ForEach(microphones) { microphone in
                        Text(microphone.name).tag(Optional(microphone.id))
                    }
                }
                Toggle("로그인 시 열기", isOn: $opensAtLogin)
                if !canPaste {
                    LabeledContent("손쉬운 사용 권한") {
                        Button("허용", action: PermissionGuide.shared.start)
                    }
                }
            }
            Section("용어") {
                TextEditor(text: $terms)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .frame(height: 96)
                    .accessibilityLabel("용어")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
    }

    private func load() {
        savedKey = (try? controller.keyStore.load()) ?? ""
        apiKey = savedKey
        terms = controller.preferences.terms.joined(separator: "\n")
        microphones = Microphone.available
        microphoneID = controller.preferences.microphoneID.flatMap { id in
            microphones.contains { $0.id == id } ? id : nil
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func saveKey() {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if key.isEmpty {
                try controller.keyStore.delete()
            } else {
                try controller.keyStore.save(key)
            }
            apiKey = key
            savedKey = key
        } catch {
            errorMessage = "API 키를 저장하지 못했습니다"
        }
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
