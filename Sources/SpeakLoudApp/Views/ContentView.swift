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

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    statusPanel
                    windowTestPanel
                    if coordinator.isRecording || !coordinator.liveTranscript.isEmpty {
                        liveTranscriptPanel
                    }
                    transcriptPanel
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(32)
            }
        }
        .safeAreaInset(edge: .bottom) {
            LiquidGlassFloatingToolbar {
                LiquidGlassButton(
                    coordinator.isRecording ? "Stoppen" : "Diktat starten",
                    systemImage: coordinator.isRecording ? "stop.circle.fill" : "mic.fill"
                ) {
                    coordinator.toggleRecordingFromUI()
                }

                LiquidGlassButton(
                    coordinator.isWindowTestModeActive ? "Test stoppen" : "Fenster-Test",
                    systemImage: "waveform.and.mic"
                ) {
                    coordinator.toggleWindowTestMode()
                }
                .disabled(coordinator.isRecording && !coordinator.isWindowTestModeActive)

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
                if coordinator.isWindowTestModeActive {
                    LiquidGlassBadge("Fenster-Test aktiv", systemImage: "waveform.and.mic")
                }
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
            } else if coordinator.isRecording {
                recordingIndicator
            } else {
                Text("Druecke den Hotkey in jeder App zum Einfuegen oder starte den Fenster-Test fuer ein lokales Live-Transkript ohne Bedienungshilfen.")
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var recordingIndicator: some View {
        HStack(spacing: 14) {
            Image(systemName: "mic.fill")
                .font(.title2)
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 6) {
                Text(
                    coordinator.isWindowTestModeActive
                        ? "Fenster-Test aktiv. Das Live-Transkript bleibt in SpeakLoud."
                        : "Live-Transkript aktiv. Automatischer Stopp nach 5 Sekunden Stille."
                )
                    .foregroundStyle(.white.opacity(0.75))

                meterBar
            }
        }
    }

    private var meterBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.15))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.green, .yellow, .orange],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(6, proxy.size.width * CGFloat(coordinator.inputMeterLevel)))
            }
        }
        .frame(height: 8)
    }

    private var windowTestPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lokaler Fenster-Test")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Startet das Instant-Live-Transkript nur im App-Fenster. Es wird kein Accessibility-Zugriff benoetigt und kein Text in andere Apps eingefuegt.")
                .foregroundStyle(.white.opacity(0.75))

            LiquidGlassButton(
                coordinator.isWindowTestModeActive
                    ? "Fenster-Test stoppen"
                    : (coordinator.isRecording ? "Aufnahme laeuft" : "Instant-Live Transkript testen"),
                systemImage: coordinator.isWindowTestModeActive ? "stop.circle.fill" : "waveform.and.mic"
            ) {
                coordinator.toggleWindowTestMode()
            }
            .disabled(coordinator.isRecording && !coordinator.isWindowTestModeActive)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var liveTranscriptPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Live-Transkript")
                .font(.headline)
                .foregroundStyle(.white)

            ScrollViewReader { proxy in
                ScrollView {
                    Text(coordinator.liveTranscript.isEmpty ? "Hoere zu ..." : coordinator.liveTranscript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(.white.opacity(coordinator.liveTranscript.isEmpty ? 0.7 : 0.9))
                        .textSelection(.enabled)
                        .id("liveTranscriptEnd")
                }
                .frame(minHeight: 120)
                .onChange(of: coordinator.liveTranscript) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("liveTranscriptEnd", anchor: .bottom)
                    }
                }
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
