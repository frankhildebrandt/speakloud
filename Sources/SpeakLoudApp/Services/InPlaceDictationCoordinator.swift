import Combine
import Foundation

@MainActor
final class InPlaceDictationCoordinator: ObservableObject {
    @Published private(set) var phase: DictationPhase = .idle
    @Published private(set) var lastTranscript = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var isRecording = false

    let hotkeyDescription = "Cmd + Shift + D"

    private let settingsStore: SettingsStore
    private let permissionsManager: PermissionsManager
    private let hotkeyService: HotkeyService
    private let audioCaptureService: AudioCaptureService
    private let transcriber: ParakeetTranscriber
    private let languageModelFactory: LanguageModelFactory

    init(
        settingsStore: SettingsStore,
        permissionsManager: PermissionsManager,
        hotkeyService: HotkeyService,
        audioCaptureService: AudioCaptureService,
        transcriber: ParakeetTranscriber,
        languageModelFactory: LanguageModelFactory
    ) {
        self.settingsStore = settingsStore
        self.permissionsManager = permissionsManager
        self.hotkeyService = hotkeyService
        self.audioCaptureService = audioCaptureService
        self.transcriber = transcriber
        self.languageModelFactory = languageModelFactory

        hotkeyService.registerToggle { [weak self] in
            self?.toggleRecordingFromHotkey()
        }
    }

    func refreshPermissions() {
        permissionsManager.refreshStatuses()
    }

    func requestPermissions() {
        permissionsManager.requestAccessibilityAccess()
        Task {
            await permissionsManager.requestMicrophoneAccess()
        }
    }

    func toggleRecordingFromUI() {
        toggleRecordingFromHotkey()
    }

    private func toggleRecordingFromHotkey() {
        errorMessage = nil

        if isRecording {
            Task {
                await stopRecordingAndInsert()
            }
        } else {
            Task {
                await startRecording()
            }
        }
    }

    private func startRecording() async {
        permissionsManager.refreshStatuses()

        if !permissionsManager.hasAccessibilityAccess {
            permissionsManager.requestAccessibilityAccess()
            errorMessage = TextInsertionError.accessibilityPermissionRequired.localizedDescription
            return
        }

        if !permissionsManager.hasMicrophoneAccess {
            await permissionsManager.requestMicrophoneAccess()
            guard permissionsManager.hasMicrophoneAccess else {
                errorMessage = "Bitte erlaube SpeakLoud den Mikrofonzugriff."
                return
            }
        }

        do {
            try audioCaptureService.startRecording()
            isRecording = true
            phase = .recording
        } catch {
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    private func stopRecordingAndInsert() async {
        do {
            let audioURL = try audioCaptureService.stopRecording()
            isRecording = false
            phase = .transcribing

            defer {
                try? FileManager.default.removeItem(at: audioURL)
            }

            let transcript = try await transcriber.transcribe(fileAt: audioURL)
            lastTranscript = transcript

            let finalText: String
            let aiSettings = settingsStore.aiSettings
            if aiSettings.postProcessingEnabled && aiSettings.canUseRemoteProvider {
                phase = .refining
                let client = languageModelFactory.makeClient(for: aiSettings)
                finalText = try await client.refine(text: transcript, instructions: aiSettings.systemPrompt)
            } else {
                finalText = transcript
            }

            phase = .inserting
            try TextInsertionService.insert(finalText)
            lastTranscript = finalText
            phase = .idle
        } catch {
            isRecording = false
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }
}
