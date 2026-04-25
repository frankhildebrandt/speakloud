import SwiftUI

@main
struct SpeakLoudApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var settingsStore: SettingsStore
    @StateObject private var permissionsManager: PermissionsManager
    @StateObject private var coordinator: InPlaceDictationCoordinator

    init() {
        let settingsStore = SettingsStore()
        let permissionsManager = PermissionsManager()
        let coordinator = InPlaceDictationCoordinator(
            settingsStore: settingsStore,
            permissionsManager: permissionsManager,
            hotkeyService: HotkeyService(),
            audioCaptureService: AudioCaptureService(),
            transcriber: ParakeetStreamingTranscriber(),
            languageModelFactory: LanguageModelFactory()
        )

        _settingsStore = StateObject(wrappedValue: settingsStore)
        _permissionsManager = StateObject(wrappedValue: permissionsManager)
        _coordinator = StateObject(wrappedValue: coordinator)
    }

    var body: some Scene {
        WindowGroup("SpeakLoud") {
            ContentView()
                .environmentObject(settingsStore)
                .environmentObject(permissionsManager)
                .environmentObject(coordinator)
                .frame(minWidth: 720, minHeight: 520)
        }

        Settings {
            SettingsView()
                .environmentObject(settingsStore)
                .environmentObject(permissionsManager)
        }
    }
}
