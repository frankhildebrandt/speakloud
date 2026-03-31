import LiquidGlassKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var coordinator: InPlaceDictationCoordinator
    @EnvironmentObject private var permissionsManager: PermissionsManager
    @EnvironmentObject private var settingsStore: SettingsStore
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.indigo.opacity(0.9), .purple.opacity(0.8), .black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                header
                statusPanel
                transcriptPanel
                Spacer()
            }
            .padding(32)
        }
        .safeAreaInset(edge: .bottom) {
            LiquidGlassFloatingToolbar {
                LiquidGlassButton(
                    coordinator.isRecording ? "Stoppen" : "Diktat starten",
                    systemImage: coordinator.isRecording ? "stop.circle.fill" : "mic.fill"
                ) {
                    coordinator.toggleRecordingFromUI()
                }

                LiquidGlassButton("Permissions", systemImage: "lock.open.display") {
                    coordinator.requestPermissions()
                }

                LiquidGlassProminentButton("Settings") {
                    openSettings()
                }
                .tint(.blue)
            }
            .padding()
        }
        .task {
            coordinator.refreshPermissions()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("SpeakLoud")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text("Globales In-Place-Diktat fuer macOS mit SwiftUI, Liquid Glass UI, Parakeet v3 und optionaler AI-Nachbearbeitung.")
                .font(.title3)
                .foregroundStyle(.white.opacity(0.85))

            HStack(spacing: 10) {
                LiquidGlassBadge("Hotkey: \(coordinator.hotkeyDescription)", systemImage: "keyboard")
                LiquidGlassBadge(permissionsManager.hasMicrophoneAccess ? "Mikrofon bereit" : "Mikrofon fehlt", systemImage: "mic")
                LiquidGlassBadge(permissionsManager.hasAccessibilityAccess ? "Bedienungshilfen bereit" : "Bedienungshilfen fehlen", systemImage: "accessibility")
                LiquidGlassBadge(settingsStore.aiSettings.provider.displayName, systemImage: "sparkles")
            }
        }
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Status")
                .font(.headline)
                .foregroundStyle(.white)

            Text(coordinator.phase.displayName)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)

            if let errorMessage = coordinator.errorMessage {
                Text(errorMessage)
                    .font(.body)
                    .foregroundStyle(.red.opacity(0.9))
            } else {
                Text("Druecke den Hotkey in jeder App, sprich und druecke ihn erneut zum Einfuegen an der Cursor-Position.")
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Letztes Ergebnis")
                .font(.headline)
                .foregroundStyle(.white)

            if coordinator.lastTranscript.isEmpty {
                Text("Noch keine Transkription vorhanden.")
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                ScrollView {
                    Text(coordinator.lastTranscript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(.white.opacity(0.9))
                        .textSelection(.enabled)
                }
                .frame(minHeight: 180)
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
