import Combine
import Foundation

@MainActor
final class InPlaceDictationCoordinator: ObservableObject {
    @Published private(set) var phase: DictationPhase = .idle
    @Published private(set) var liveTranscript = ""
    @Published private(set) var lastTranscript = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var isRecording = false
    @Published private(set) var isWindowTestModeActive = false
    @Published private(set) var inputMeterLevel: Float = 0

    let hotkeyDescription = "Cmd + Shift + D"

    private enum DictationMode {
        case inPlace
        case windowTest
    }

    private let settingsStore: SettingsStore
    private let permissionsManager: PermissionsManager
    private let hotkeyService: HotkeyService
    private let audioCaptureService: AudioCaptureService
    private let transcriber: ParakeetStreamingTranscriber
    private let languageModelFactory: LanguageModelFactory
    private var activeDictationMode: DictationMode?
    private var audioContinuation: AsyncStream<CapturedAudioBuffer>.Continuation?
    private var audioProcessingTask: Task<Void, Never>?
    private var isFinalizing = false
    private var smoothedMeterLevel: Float = 0

    init(
        settingsStore: SettingsStore,
        permissionsManager: PermissionsManager,
        hotkeyService: HotkeyService,
        audioCaptureService: AudioCaptureService,
        transcriber: ParakeetStreamingTranscriber,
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
        toggleRecording(mode: .inPlace)
    }

    func toggleWindowTestMode() {
        toggleRecording(mode: .windowTest)
    }

    private func toggleRecordingFromHotkey() {
        toggleRecording(mode: .inPlace)
    }

    private func toggleRecording(mode: DictationMode) {
        errorMessage = nil

        if isRecording {
            Task {
                await finalizeRecording()
            }
        } else {
            Task {
                await startRecording(mode: mode)
            }
        }
    }

    private func startRecording(mode: DictationMode) async {
        permissionsManager.refreshStatuses()

        if mode == .inPlace && !permissionsManager.hasAccessibilityAccess {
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
            liveTranscript = ""
            inputMeterLevel = 0
            smoothedMeterLevel = 0
            isFinalizing = false
            activeDictationMode = mode

            var streamContinuation: AsyncStream<CapturedAudioBuffer>.Continuation?
            let audioStream = AsyncStream<CapturedAudioBuffer>(bufferingPolicy: .bufferingNewest(64)) {
                streamContinuation = $0
            }
            let continuation = streamContinuation
            audioContinuation = continuation

            try await transcriber.prepare(
                onPartialTranscript: { [weak self] transcript in
                    Task { @MainActor [weak self] in
                        self?.liveTranscript = transcript
                    }
                },
                onEndOfUtterance: { [weak self] _ in
                    Task { @MainActor [weak self] in
                        await self?.finalizeRecording()
                    }
                }
            )

            audioProcessingTask = Task { [weak self, audioStream, transcriber] in
                do {
                    for await capture in audioStream {
                        await MainActor.run {
                            self?.updateMeter(with: capture.level)
                        }
                        try await transcriber.process(capture.buffer)
                    }
                } catch {
                    await MainActor.run {
                        self?.handleStreamingError(error)
                    }
                }
            }

            try audioCaptureService.startRecording { capturedBuffer in
                continuation?.yield(capturedBuffer)
            }
            isRecording = true
            isWindowTestModeActive = mode == .windowTest
            phase = .recording
        } catch {
            audioContinuation?.finish()
            audioContinuation = nil
            audioProcessingTask?.cancel()
            audioProcessingTask = nil
            await transcriber.reset()
            activeDictationMode = nil
            isWindowTestModeActive = false
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    private func finalizeRecording() async {
        guard isRecording, !isFinalizing else {
            return
        }

        isFinalizing = true
        let mode = activeDictationMode ?? .inPlace

        do {
            try audioCaptureService.stopRecording()
            isRecording = false
            inputMeterLevel = 0
            smoothedMeterLevel = 0
            audioContinuation?.finish()
            audioContinuation = nil
            await audioProcessingTask?.value
            audioProcessingTask = nil
            phase = .transcribing

            let transcript = try await transcriber.finish()
            lastTranscript = transcript

            let finalText: String
            let aiSettings = settingsStore.aiSettings
            if mode == .inPlace && aiSettings.postProcessingEnabled && aiSettings.canUseRemoteProvider {
                phase = .refining
                let client = languageModelFactory.makeClient(for: aiSettings)
                finalText = try await client.refine(text: transcript, instructions: aiSettings.systemPrompt)
            } else {
                finalText = transcript
            }

            if mode == .inPlace {
                phase = .inserting
                try TextInsertionService.insert(finalText)
            }

            lastTranscript = finalText
            liveTranscript = ""
            activeDictationMode = nil
            isWindowTestModeActive = false
            phase = .idle
        } catch {
            await failRecording(with: error)
        }

        isFinalizing = false
    }

    private func updateMeter(with rawLevel: Float) {
        let smoothing: Float = rawLevel > smoothedMeterLevel ? 0.35 : 0.12
        smoothedMeterLevel += (rawLevel - smoothedMeterLevel) * smoothing
        inputMeterLevel = min(max(smoothedMeterLevel, 0), 1)
    }

    private func handleStreamingError(_ error: Error) {
        guard !isFinalizing else {
            return
        }

        Task {
            await failRecording(with: error)
        }
    }

    private func failRecording(with error: Error) async {
        if audioCaptureService.isRecording {
            try? audioCaptureService.stopRecording()
        }

        isRecording = false
        isFinalizing = false
        inputMeterLevel = 0
        smoothedMeterLevel = 0
        audioContinuation?.finish()
        audioContinuation = nil
        audioProcessingTask?.cancel()
        audioProcessingTask = nil
        await transcriber.reset()
        activeDictationMode = nil
        isWindowTestModeActive = false
        phase = .idle
        errorMessage = error.localizedDescription
    }
}
