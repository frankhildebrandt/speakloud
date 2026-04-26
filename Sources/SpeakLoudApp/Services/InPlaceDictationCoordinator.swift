import Combine
import FluidAudio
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
    @Published private(set) var transcriberPreloadState: TranscriberPreloadState = .idle

    let hotkeyDescription = "Cmd + Shift + D"

    private enum DictationMode {
        case inPlace
        case windowTest
    }

    private let settingsStore: SettingsStore
    private let permissionsManager: PermissionsManager
    private let audioDeviceManager: AudioDeviceManager
    private let hotkeyService: HotkeyService
    private let audioCaptureService: AudioCaptureService
    private let transcriberRegistry: TranscriberRegistry
    private let liveTranscriber: ParakeetStreamingTranscriber
    private let languageModelFactory: LanguageModelFactory
    private weak var recordingHUDWindowPresenter: RecordingHUDWindowPresenter?
    private var activeDictationMode: DictationMode?
    private var activeTranscriptionModel: TranscriptionModel?
    private var activeDictationLanguage: DictationLanguage?
    private var audioContinuation: AsyncStream<CapturedAudioBuffer>.Continuation?
    private var audioProcessingTask: Task<Void, Never>?
    private var liveCorrectionTask: Task<Void, Never>?
    private var preloadTask: Task<Void, Never>?
    private var loadedTranscriptionModelID: String?
    private var isFinalizing = false
    private var liveTranscriptionErrorShown = false
    private var lastLiveCorrectionSampleCount = 0
    private var suppressStreamingUpdatesUntil = Date.distantPast
    private var smoothedMeterLevel: Float = 0
    private var capturedAudioSamples: [Float] = []

    private let sampleRate = 16_000

    init(
        settingsStore: SettingsStore,
        permissionsManager: PermissionsManager,
        audioDeviceManager: AudioDeviceManager,
        hotkeyService: HotkeyService,
        audioCaptureService: AudioCaptureService,
        transcriberRegistry: TranscriberRegistry,
        liveTranscriber: ParakeetStreamingTranscriber,
        languageModelFactory: LanguageModelFactory
    ) {
        self.settingsStore = settingsStore
        self.permissionsManager = permissionsManager
        self.audioDeviceManager = audioDeviceManager
        self.hotkeyService = hotkeyService
        self.audioCaptureService = audioCaptureService
        self.transcriberRegistry = transcriberRegistry
        self.liveTranscriber = liveTranscriber
        self.languageModelFactory = languageModelFactory

        hotkeyService.registerToggle { [weak self] in
            self?.toggleRecordingFromHotkey()
        }
    }

    func setRecordingHUDWindowPresenter(_ presenter: RecordingHUDWindowPresenter) {
        recordingHUDWindowPresenter = presenter
    }

    func refreshPermissions() {
        permissionsManager.refreshStatuses()
    }

    func requestPermissions() {
        guard permissionsManager.canRequestPrivacyPermissions else {
            errorMessage = permissionsManager.appBundleRequiredMessage
            return
        }

        permissionsManager.requestAccessibilityAccess()
        Task {
            _ = await permissionsManager.requestMicrophoneAccess()
        }
    }

    func preloadTranscriberModel() {
        let model = settingsStore.selectedTranscriptionModel
        if transcriberPreloadState == .ready, loadedTranscriptionModelID == model.id {
            return
        }

        switch transcriberPreloadState {
        case .loading where loadedTranscriptionModelID == model.id:
            return
        case .idle, .loading, .ready, .failed:
            break
        }

        preloadTask?.cancel()
        loadedTranscriptionModelID = model.id
        transcriberPreloadState = .loading
        preloadTask = Task { [weak self, model] in
            guard let self else { return }

            do {
                try await self.transcriberRegistry.preload(model: model)
                guard !Task.isCancelled else { return }
                if self.settingsStore.selectedTranscriptionModelID == model.id {
                    self.transcriberPreloadState = .ready
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.transcriberPreloadState = .failed(error.localizedDescription)
            }

            self.preloadTask = nil
        }
    }

    func transcriptionModelDidChange() {
        guard !isRecording else {
            transcriberPreloadState = .idle
            loadedTranscriptionModelID = nil
            return
        }

        preloadTask?.cancel()
        preloadTask = nil
        loadedTranscriptionModelID = nil
        transcriberPreloadState = .idle
        preloadTranscriberModel()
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
            guard permissionsManager.canRequestPrivacyPermissions else {
                errorMessage = permissionsManager.appBundleRequiredMessage
                return
            }

            permissionsManager.requestAccessibilityAccess()
            errorMessage = TextInsertionError.accessibilityPermissionRequired.localizedDescription
            return
        }

        if !permissionsManager.hasMicrophoneAccess {
            _ = await permissionsManager.requestMicrophoneAccess()
            guard permissionsManager.hasMicrophoneAccess else {
                errorMessage = microphonePermissionMessage
                return
            }
        }

        do {
            liveTranscript = ""
            inputMeterLevel = 0
            smoothedMeterLevel = 0
            capturedAudioSamples.removeAll(keepingCapacity: true)
            lastLiveCorrectionSampleCount = 0
            liveCorrectionTask?.cancel()
            liveCorrectionTask = nil
            liveTranscriptionErrorShown = false
            suppressStreamingUpdatesUntil = .distantPast
            isFinalizing = false
            activeDictationMode = mode
            let transcriptionModel = settingsStore.selectedTranscriptionModel
            let dictationLanguage = settingsStore.dictationLanguage
            activeTranscriptionModel = transcriptionModel
            activeDictationLanguage = dictationLanguage

            var streamContinuation: AsyncStream<CapturedAudioBuffer>.Continuation?
            let audioStream = AsyncStream<CapturedAudioBuffer>(bufferingPolicy: .bufferingNewest(64)) {
                streamContinuation = $0
            }
            let continuation = streamContinuation
            audioContinuation = continuation

            if transcriberPreloadState != .ready || loadedTranscriptionModelID != transcriptionModel.id {
                transcriberPreloadState = .loading
                do {
                    try await transcriberRegistry.preload(model: transcriptionModel)
                    loadedTranscriptionModelID = transcriptionModel.id
                    transcriberPreloadState = .ready
                } catch {
                    transcriberPreloadState = .failed(error.localizedDescription)
                    throw error
                }
            }

            var liveTranscriptionEnabled = false
            do {
                try await liveTranscriber.prepare(
                    onPartialTranscript: { [weak self] transcript in
                        Task { @MainActor [weak self] in
                            self?.applyStreamingTranscript(transcript)
                        }
                    },
                    onEndOfUtterance: { [weak self] _ in
                        Task { @MainActor [weak self] in
                            self?.scheduleLiveCorrectionIfNeeded(force: true)
                        }
                    }
                )
                liveTranscriptionEnabled = true
            } catch {
                errorMessage = "Live-Transkript ist nicht verfuegbar. Finale Transkription laeuft weiterhin lokal."
            }

            audioProcessingTask = Task { [weak self, audioStream, liveTranscriber, liveTranscriptionEnabled] in
                let converter = AudioConverter()
                var shouldProcessLiveTranscript = liveTranscriptionEnabled

                do {
                    for await capture in audioStream {
                        let samples = try converter.resampleBuffer(capture.buffer)
                        await MainActor.run {
                            self?.capturedAudioSamples.append(contentsOf: samples)
                            self?.updateMeter(with: capture.level)
                            self?.scheduleLiveCorrectionIfNeeded()
                        }

                        if shouldProcessLiveTranscript {
                            do {
                                try await liveTranscriber.process(capture.buffer)
                            } catch {
                                shouldProcessLiveTranscript = false
                                await MainActor.run {
                                    self?.handleLiveTranscriptionError(error)
                                }
                            }
                        }
                    }
                } catch {
                    await MainActor.run {
                        self?.handleAudioProcessingError(error)
                    }
                }
            }

            audioDeviceManager.refresh()
            let selectedDeviceUID = audioDeviceManager.deviceUID(for: settingsStore.selectedMicrophoneID)
            do {
                try audioCaptureService.startRecording(selectedDeviceUID: selectedDeviceUID) { capturedBuffer in
                    continuation?.yield(capturedBuffer)
                }
            } catch AudioCaptureError.failedToSelectInputDevice where selectedDeviceUID != nil {
                try audioCaptureService.startRecording(selectedDeviceUID: nil) { capturedBuffer in
                    continuation?.yield(capturedBuffer)
                }
                errorMessage = "Das ausgewaehlte Mikrofon konnte nicht aktiviert werden. Aufnahme laeuft mit dem Systemstandard."
            }
            isRecording = true
            isWindowTestModeActive = mode == .windowTest
            phase = .recording
            if mode == .inPlace {
                recordingHUDWindowPresenter?.show()
            }
        } catch {
            if mode == .inPlace {
                recordingHUDWindowPresenter?.hide()
            }
            audioContinuation?.finish()
            audioContinuation = nil
            audioProcessingTask?.cancel()
            audioProcessingTask = nil
            liveCorrectionTask?.cancel()
            liveCorrectionTask = nil
            await liveTranscriber.reset()
            capturedAudioSamples.removeAll(keepingCapacity: true)
            activeDictationMode = nil
            activeTranscriptionModel = nil
            activeDictationLanguage = nil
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
        if mode == .inPlace {
            recordingHUDWindowPresenter?.hide()
        }
        liveCorrectionTask?.cancel()
        liveCorrectionTask = nil

        do {
            try audioCaptureService.stopRecording()
            isRecording = false
            inputMeterLevel = 0
            smoothedMeterLevel = 0
            audioContinuation?.finish()
            audioContinuation = nil
            await audioProcessingTask?.value
            audioProcessingTask = nil
            await liveTranscriber.reset()
            phase = .transcribing

            let samples = capturedAudioSamples
            capturedAudioSamples.removeAll(keepingCapacity: true)
            let transcriptionModel = activeTranscriptionModel ?? settingsStore.selectedTranscriptionModel
            let dictationLanguage = activeDictationLanguage ?? settingsStore.dictationLanguage
            let transcript = try await transcriberRegistry.transcribe(
                samples: samples,
                model: transcriptionModel,
                language: dictationLanguage
            )
            lastTranscript = transcript

            let finalText: String
            let aiSettings = settingsStore.aiSettings
            if mode == .inPlace && aiSettings.postProcessingEnabled && aiSettings.canUseRemoteProvider {
                phase = .refining
                let client = languageModelFactory.makeClient(for: aiSettings)
                finalText = try await client.refine(
                    text: transcript,
                    instructions: refinementInstructions(for: settingsStore.activeRefinementPromptContent)
                )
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
            activeTranscriptionModel = nil
            activeDictationLanguage = nil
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

    private func applyStreamingTranscript(_ transcript: String) {
        guard isRecording, !isFinalizing, Date() >= suppressStreamingUpdatesUntil else {
            return
        }

        let trimmedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTranscript.isEmpty else {
            return
        }

        liveTranscript = trimmedTranscript
    }

    private func scheduleLiveCorrectionIfNeeded(force: Bool = false) {
        guard isRecording, !isFinalizing, liveCorrectionTask == nil else {
            return
        }

        let sampleCount = capturedAudioSamples.count
        let minimumSampleCount = sampleRate * settingsStore.liveCorrectionMinimumSeconds
        guard sampleCount >= minimumSampleCount else {
            return
        }

        let intervalSampleCount = sampleRate * settingsStore.liveCorrectionIntervalSeconds
        guard force || sampleCount - lastLiveCorrectionSampleCount >= intervalSampleCount else {
            return
        }

        lastLiveCorrectionSampleCount = sampleCount
        let samples = capturedAudioSamples
        let model = activeTranscriptionModel ?? settingsStore.selectedTranscriptionModel
        let language = activeDictationLanguage ?? settingsStore.dictationLanguage
        let transcriberRegistry = transcriberRegistry

        liveCorrectionTask = Task { [weak self, samples, model, language, transcriberRegistry] in
            do {
                let transcript = try await transcriberRegistry.transcribe(
                    samples: samples,
                    model: model,
                    language: language
                )
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.applyLiveCorrection(transcript, model: model)
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.liveCorrectionTask = nil
                }
            }
        }
    }

    private func applyLiveCorrection(_ transcript: String, model: TranscriptionModel) {
        liveCorrectionTask = nil
        guard isRecording, !isFinalizing, activeTranscriptionModel?.id == model.id else {
            return
        }

        let trimmedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTranscript.isEmpty else {
            return
        }

        liveTranscript = trimmedTranscript
        suppressStreamingUpdatesUntil = Date().addingTimeInterval(1.5)
    }

    private func handleLiveTranscriptionError(_ error: Error) {
        guard !liveTranscriptionErrorShown else {
            return
        }

        liveTranscriptionErrorShown = true
        if errorMessage == nil {
            errorMessage = "Live-Transkript wurde angehalten. Finale Transkription laeuft weiterhin lokal."
        }
    }

    private func handleAudioProcessingError(_ error: Error) {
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
        recordingHUDWindowPresenter?.hide()
        audioContinuation?.finish()
        audioContinuation = nil
        audioProcessingTask?.cancel()
        audioProcessingTask = nil
        liveCorrectionTask?.cancel()
        liveCorrectionTask = nil
        await liveTranscriber.reset()
        capturedAudioSamples.removeAll(keepingCapacity: true)
        activeDictationMode = nil
        activeTranscriptionModel = nil
        activeDictationLanguage = nil
        isWindowTestModeActive = false
        phase = .idle
        errorMessage = error.localizedDescription
    }

    private var microphonePermissionMessage: String {
        if permissionsManager.canRequestPrivacyPermissions {
            return "Bitte erlaube SpeakLoud den Mikrofonzugriff."
        }

        return permissionsManager.appBundleRequiredMessage
    }

    private func refinementInstructions(for systemPrompt: String) -> String {
        guard let languageInstruction = settingsStore.dictationLanguage.refinementInstruction else {
            return systemPrompt
        }

        return "\(systemPrompt)\n\n\(languageInstruction)"
    }
}
