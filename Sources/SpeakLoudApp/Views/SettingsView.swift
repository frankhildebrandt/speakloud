import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var permissionsManager: PermissionsManager
    @EnvironmentObject private var audioDeviceManager: AudioDeviceManager
    @EnvironmentObject private var coordinator: InPlaceDictationCoordinator

    @State private var selection: SettingsCategory = .general

    var body: some View {
        HStack(spacing: 0) {
            sidebar

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                Text(selection.title)
                    .font(.title2.weight(.semibold))
                    .padding([.horizontal, .top], 24)

                selectedPane
            }
        }
        .frame(minWidth: 820, minHeight: 560)
    }

    private var sidebar: some View {
        List(selection: $selection) {
            ForEach(SettingsCategory.allCases) { category in
                Label(category.title, systemImage: category.systemImage)
                    .tag(category)
            }
        }
        .listStyle(.sidebar)
        .frame(width: 200)
    }

    @ViewBuilder
    private var selectedPane: some View {
        switch selection {
        case .general:
            generalPane
        case .audio:
            audioPane
        case .aiPrompts:
            aiPromptsPane
        case .privacy:
            privacyPane
        }
    }

    private var generalPane: some View {
        Form {
            Section("Diktat") {
                Picker("Sprache", selection: dictationLanguageBinding) {
                    ForEach(DictationLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }

                Picker("Transkriptionsmodell", selection: transcriptionModelBinding) {
                    ForEach(TranscriptionModel.allSupported) { model in
                        Text(model.displayName).tag(model.id)
                    }
                }

                Text(settingsStore.selectedTranscriptionModel.detail)
                    .foregroundStyle(.secondary)

                Text(settingsStore.selectedTranscriptionModel.downloadNote)
                    .foregroundStyle(.secondary)

                if settingsStore.selectedTranscriptionModel.isEnglishOnly,
                   settingsStore.dictationLanguage != .english {
                    Text("Hinweis: Dieses WhisperKit-Modell ist English Only. Fuer Automatisch, Deutsch und andere Sprachen bitte ein mehrsprachiges WhisperKit-Modell oder Parakeet verwenden.")
                        .foregroundStyle(.orange)
                }

                LabeledContent("Transcriber") {
                    Text(coordinator.transcriberPreloadState.detailText)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Hybrid-Live-Transkript") {
                Stepper(value: liveCorrectionMinimumSecondsBinding, in: SettingsStore.liveCorrectionSecondsRange) {
                    LabeledContent("Erste Bereinigung") {
                        Text("\(settingsStore.liveCorrectionMinimumSeconds) s")
                            .foregroundStyle(.secondary)
                    }
                }

                Stepper(value: liveCorrectionIntervalSecondsBinding, in: SettingsStore.liveCorrectionSecondsRange) {
                    LabeledContent("Weitere Bereinigungen") {
                        Text("alle \(settingsStore.liveCorrectionIntervalSeconds) s")
                            .foregroundStyle(.secondary)
                    }
                }

                Text("Das schnelle Live-Transkript bleibt sofort sichtbar. Diese Werte steuern, wann es zwischendurch mit dem ausgewaehlten mehrsprachigen Modell geglaettet wird.")
                    .foregroundStyle(.secondary)
            }

            Section("Kurzbefehl") {
                LabeledContent("Diktat starten") {
                    Text(coordinator.hotkeyDescription)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var audioPane: some View {
        Form {
            Section("Eingabe") {
                Picker("Mikrofon", selection: microphoneBinding) {
                    Text("Systemstandard")
                        .tag(Optional<String>.none)

                    ForEach(audioDeviceManager.inputDevices) { device in
                        Text(device.isDefault ? "\(device.name) (Systemstandard)" : device.name)
                            .tag(Optional(device.persistentID))
                    }
                }

                AppKitActionButton("Geraete aktualisieren") {
                    audioDeviceManager.refresh()
                    if audioDeviceManager.deviceUID(for: settingsStore.selectedMicrophoneID) == nil {
                        settingsStore.selectedMicrophoneID = nil
                    }
                }

                if audioDeviceManager.inputDevices.isEmpty {
                    Text("Es wurden keine Eingabegeraete gefunden.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Hinweis") {
                Text("Ein Mikrofonwechsel greift ab der naechsten Aufnahme. Laufende Aufnahmen werden nicht automatisch umgeschaltet.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .onAppear {
            audioDeviceManager.refresh()
        }
    }

    private var aiPromptsPane: some View {
        Form {
            Section("AI Provider") {
                Picker("Provider", selection: providerBinding) {
                    ForEach(AIProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }

                TextField("Model", text: binding(\.modelName))
                    .textFieldStyle(.roundedBorder)

                TextField("Base URL", text: binding(\.baseURL))
                    .textFieldStyle(.roundedBorder)

                SecureField("API Key", text: binding(\.apiKey))
                    .textFieldStyle(.roundedBorder)

                Toggle("AI-Nachbearbeitung aktivieren", isOn: binding(\.postProcessingEnabled))

                AppKitActionButton("Provider Defaults laden") {
                    settingsStore.resetProviderDefaults()
                }
            }

            Section("Refinement Prompts") {
                Picker("Aktiver Prompt", selection: activePromptIDBinding) {
                    ForEach(settingsStore.refinementPrompts) { prompt in
                        Text(prompt.name).tag(prompt.id)
                    }
                }

                HStack {
                    AppKitActionButton("Neu") {
                        settingsStore.addRefinementPrompt()
                    }

                    AppKitActionButton("Duplizieren") {
                        settingsStore.duplicateRefinementPrompt(settingsStore.activeRefinementPromptID)
                    }

                    AppKitActionButton("Loeschen", isEnabled: canDeleteActivePrompt) {
                        settingsStore.deleteRefinementPrompt(settingsStore.activeRefinementPromptID)
                    }
                }

                TextField("Name", text: activePromptNameBinding)
                    .textFieldStyle(.roundedBorder)

                TextEditor(text: activePromptContentBinding)
                    .font(.body)
                    .frame(minHeight: 180)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(.quaternary)
                    }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var privacyPane: some View {
        Form {
            Section("Berechtigungen") {
                Label(
                    permissionsManager.hasMicrophoneAccess ? "Mikrofon ist autorisiert" : "Mikrofonzugriff fehlt",
                    systemImage: "mic"
                )
                Label(
                    permissionsManager.hasAccessibilityAccess ? "Bedienungshilfen sind autorisiert" : "Bedienungshilfen-Zugriff fehlt",
                    systemImage: "accessibility"
                )

                HStack {
                    AppKitActionButton("Permissions pruefen") {
                        permissionsManager.refreshStatuses()
                    }

                    AppKitActionButton("Permissions anfordern", isProminent: true) {
                        permissionsManager.requestAccessibilityAccess()
                        Task {
                            _ = await permissionsManager.requestMicrophoneAccess()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var microphoneBinding: Binding<String?> {
        Binding(
            get: { settingsStore.selectedMicrophoneID },
            set: { settingsStore.selectedMicrophoneID = $0 }
        )
    }

    private var activePromptIDBinding: Binding<RefinementPrompt.ID> {
        Binding(
            get: { settingsStore.activeRefinementPromptID },
            set: { settingsStore.selectRefinementPrompt($0) }
        )
    }

    private var activePromptNameBinding: Binding<String> {
        Binding(
            get: { settingsStore.activeRefinementPrompt.name },
            set: { newName in
                var prompt = settingsStore.activeRefinementPrompt
                prompt.name = newName
                settingsStore.updateRefinementPrompt(prompt)
            }
        )
    }

    private var activePromptContentBinding: Binding<String> {
        Binding(
            get: { settingsStore.activeRefinementPrompt.content },
            set: { newContent in
                var prompt = settingsStore.activeRefinementPrompt
                prompt.content = newContent
                settingsStore.updateRefinementPrompt(prompt)
            }
        )
    }

    private var canDeleteActivePrompt: Bool {
        !settingsStore.activeRefinementPrompt.isBuiltIn && settingsStore.refinementPrompts.count > 1
    }

    private var providerBinding: Binding<AIProvider> {
        Binding(
            get: { settingsStore.aiSettings.provider },
            set: { newProvider in
                settingsStore.aiSettings.applyProviderDefaults(for: newProvider)
            }
        )
    }

    private var dictationLanguageBinding: Binding<DictationLanguage> {
        Binding(
            get: { settingsStore.dictationLanguage },
            set: { settingsStore.dictationLanguage = $0 }
        )
    }

    private var transcriptionModelBinding: Binding<String> {
        Binding(
            get: { settingsStore.selectedTranscriptionModelID },
            set: { newModelID in
                settingsStore.selectedTranscriptionModelID = newModelID
                coordinator.transcriptionModelDidChange()
            }
        )
    }

    private var liveCorrectionMinimumSecondsBinding: Binding<Int> {
        Binding(
            get: { settingsStore.liveCorrectionMinimumSeconds },
            set: { settingsStore.liveCorrectionMinimumSeconds = $0 }
        )
    }

    private var liveCorrectionIntervalSecondsBinding: Binding<Int> {
        Binding(
            get: { settingsStore.liveCorrectionIntervalSeconds },
            set: { settingsStore.liveCorrectionIntervalSeconds = $0 }
        )
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<AIModelSettings, Value>) -> Binding<Value> {
        Binding(
            get: { settingsStore.aiSettings[keyPath: keyPath] },
            set: { newValue in
                settingsStore.aiSettings[keyPath: keyPath] = newValue
            }
        )
    }
}

private enum SettingsCategory: String, CaseIterable, Identifiable {
    case general
    case audio
    case aiPrompts
    case privacy

    var id: Self { self }

    var title: String {
        switch self {
        case .general:
            return "Allgemein"
        case .audio:
            return "Audio"
        case .aiPrompts:
            return "AI & Prompts"
        case .privacy:
            return "Datenschutz"
        }
    }

    var systemImage: String {
        switch self {
        case .general:
            return "gearshape"
        case .audio:
            return "mic"
        case .aiPrompts:
            return "text.bubble"
        case .privacy:
            return "hand.raised"
        }
    }
}
