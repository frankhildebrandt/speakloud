import SwiftUI

@main
struct SpeakLoudApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var settingsStore: SettingsStore
    @StateObject private var permissionsManager: PermissionsManager
    @StateObject private var audioDeviceManager: AudioDeviceManager
    @StateObject private var coordinator: InPlaceDictationCoordinator
    @StateObject private var settingsWindowPresenter: SettingsWindowPresenter
    @StateObject private var recordingHUDWindowPresenter: RecordingHUDWindowPresenter

    init() {
        let settingsStore = SettingsStore()
        let permissionsManager = PermissionsManager()
        let audioDeviceManager = AudioDeviceManager()
        let coordinator = InPlaceDictationCoordinator(
            settingsStore: settingsStore,
            permissionsManager: permissionsManager,
            audioDeviceManager: audioDeviceManager,
            hotkeyService: HotkeyService(),
            audioCaptureService: AudioCaptureService(),
            transcriberRegistry: TranscriberRegistry(),
            liveTranscriber: ParakeetStreamingTranscriber(),
            languageModelFactory: LanguageModelFactory()
        )
        let recordingHUDWindowPresenter = RecordingHUDWindowPresenter(coordinator: coordinator)
        coordinator.setRecordingHUDWindowPresenter(recordingHUDWindowPresenter)
        let settingsWindowPresenter = SettingsWindowPresenter(
            settingsStore: settingsStore,
            permissionsManager: permissionsManager,
            audioDeviceManager: audioDeviceManager,
            coordinator: coordinator
        )

        _settingsStore = StateObject(wrappedValue: settingsStore)
        _permissionsManager = StateObject(wrappedValue: permissionsManager)
        _audioDeviceManager = StateObject(wrappedValue: audioDeviceManager)
        _coordinator = StateObject(wrappedValue: coordinator)
        _settingsWindowPresenter = StateObject(wrappedValue: settingsWindowPresenter)
        _recordingHUDWindowPresenter = StateObject(wrappedValue: recordingHUDWindowPresenter)
    }

    var body: some Scene {
        WindowGroup("SpeakLoud") {
            ContentView()
                .environmentObject(settingsStore)
                .environmentObject(permissionsManager)
                .environmentObject(audioDeviceManager)
                .environmentObject(coordinator)
                .environmentObject(settingsWindowPresenter)
                .frame(minWidth: 980, minHeight: 680)
        }
    }
}
