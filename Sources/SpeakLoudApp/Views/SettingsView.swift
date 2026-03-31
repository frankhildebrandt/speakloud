import LiquidGlassKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var permissionsManager: PermissionsManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.largeTitle.weight(.bold))

                GroupBox("AI Model") {
                    VStack(alignment: .leading, spacing: 16) {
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

                        Text("System Prompt")
                            .font(.headline)

                        TextEditor(text: binding(\.systemPrompt))
                            .frame(minHeight: 140)
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(.quaternary)
                            }

                        HStack {
                            LiquidGlassButton("Provider Defaults laden") {
                                settingsStore.resetProviderDefaults()
                            }

                            LiquidGlassButton("Permissions pruefen") {
                                permissionsManager.refreshStatuses()
                            }
                        }
                    }
                    .padding(.top, 8)
                }

                GroupBox("Permissions") {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(permissionsManager.hasMicrophoneAccess ? "Mikrofon ist autorisiert" : "Mikrofonzugriff fehlt", systemImage: "mic")
                        Label(permissionsManager.hasAccessibilityAccess ? "Bedienungshilfen sind autorisiert" : "Bedienungshilfen-Zugriff fehlt", systemImage: "accessibility")

                        LiquidGlassProminentButton("Permissions anfordern") {
                            permissionsManager.requestAccessibilityAccess()
                            Task {
                                await permissionsManager.requestMicrophoneAccess()
                            }
                        }
                        .tint(.blue)
                    }
                    .padding(.top, 8)
                }
            }
            .padding(24)
        }
        .frame(width: 640, height: 520)
    }

    private var providerBinding: Binding<AIProvider> {
        Binding(
            get: { settingsStore.aiSettings.provider },
            set: { newProvider in
                settingsStore.aiSettings.applyProviderDefaults(for: newProvider)
            }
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
