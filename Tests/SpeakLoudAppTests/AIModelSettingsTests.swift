import Foundation
import Testing
@testable import SpeakLoudApp

struct AIModelSettingsTests {
    @Test("provider defaults update model and base URL")
    func providerDefaultsUpdateModelAndBaseURL() {
        var settings = AIModelSettings.default

        settings.applyProviderDefaults(for: .ollama)

        #expect(settings.provider == .ollama)
        #expect(settings.modelName == "llama3.2")
        #expect(settings.baseURL == "http://127.0.0.1:11434/v1")
    }

    @Test("factory uses anthropic client only for anthropic")
    func factoryChoosesCorrectClient() {
        let factory = LanguageModelFactory(session: .shared)
        let anthropicClient = factory.makeClient(
            for: AIModelSettings(
                provider: .anthropic,
                modelName: "claude-3-7-sonnet-latest",
                baseURL: "https://api.anthropic.com/v1",
                apiKey: "secret",
                systemPrompt: "prompt",
                postProcessingEnabled: true
            )
        )
        let openAIClient = factory.makeClient(for: .default)

        #expect(String(describing: type(of: anthropicClient)) == "AnthropicClient")
        #expect(String(describing: type(of: openAIClient)) == "OpenAICompatibleClient")
    }

    @MainActor
    @Test("dictation language defaults to automatic")
    func dictationLanguageDefaultsToAutomatic() {
        let suiteName = "speakloud.tests.dictation-language-default.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)

        #expect(settingsStore.dictationLanguage == .automatic)
    }

    @MainActor
    @Test("dictation language persists separately from AI settings")
    func dictationLanguagePersistsSeparatelyFromAISettings() {
        let suiteName = "speakloud.tests.dictation-language-persistence.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstStore = SettingsStore(defaults: defaults)
        firstStore.dictationLanguage = .german

        let secondStore = SettingsStore(defaults: defaults)

        #expect(secondStore.dictationLanguage == .german)
        #expect(secondStore.aiSettings == .default)
    }

    @MainActor
    @Test("custom system prompt migrates into refinement prompts")
    func customSystemPromptMigratesIntoRefinementPrompts() throws {
        let suiteName = "speakloud.tests.prompt-migration.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var aiSettings = AIModelSettings.default
        aiSettings.systemPrompt = "Make this text concise and friendly."
        let data = try JSONEncoder().encode(aiSettings)
        defaults.set(data, forKey: "speakloud.ai-settings")

        let settingsStore = SettingsStore(defaults: defaults)

        #expect(settingsStore.refinementPrompts[0].name == "Migrierter Prompt")
        #expect(settingsStore.activeRefinementPromptContent == "Make this text concise and friendly.")
        #expect(settingsStore.refinementPrompts.contains(RefinementPrompt.defaultPrompt))
    }

    @MainActor
    @Test("refinement prompt selection persists")
    func refinementPromptSelectionPersists() {
        let suiteName = "speakloud.tests.prompt-selection.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstStore = SettingsStore(defaults: defaults)
        let promptID = firstStore.addRefinementPrompt()
        var prompt = firstStore.activeRefinementPrompt
        prompt.name = "Meeting Notes"
        prompt.content = "Clean up meeting notes and keep action items."
        firstStore.updateRefinementPrompt(prompt)
        firstStore.selectRefinementPrompt(promptID)

        let secondStore = SettingsStore(defaults: defaults)

        #expect(secondStore.activeRefinementPromptID == promptID)
        #expect(secondStore.activeRefinementPrompt.name == "Meeting Notes")
        #expect(secondStore.activeRefinementPromptContent == "Clean up meeting notes and keep action items.")
    }

    @MainActor
    @Test("selected microphone persists independently")
    func selectedMicrophonePersistsIndependently() {
        let suiteName = "speakloud.tests.microphone-selection.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstStore = SettingsStore(defaults: defaults)
        firstStore.selectedMicrophoneID = "123"

        let secondStore = SettingsStore(defaults: defaults)

        #expect(secondStore.selectedMicrophoneID == "123")
        #expect(secondStore.aiSettings == .default)
    }

    @MainActor
    @Test("transcription model defaults to Parakeet")
    func transcriptionModelDefaultsToParakeet() {
        let suiteName = "speakloud.tests.transcription-model-default.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)

        #expect(settingsStore.selectedTranscriptionModelID == TranscriptionModel.defaultModel.id)
        #expect(settingsStore.selectedTranscriptionModel == .defaultModel)
    }

    @MainActor
    @Test("transcription model persists separately")
    func transcriptionModelPersistsSeparately() {
        let suiteName = "speakloud.tests.transcription-model-persistence.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstStore = SettingsStore(defaults: defaults)
        firstStore.selectedTranscriptionModelID = TranscriptionModel.whisperSmall.id

        let secondStore = SettingsStore(defaults: defaults)

        #expect(secondStore.selectedTranscriptionModelID == TranscriptionModel.whisperSmall.id)
        #expect(secondStore.selectedTranscriptionModel == .whisperSmall)
        #expect(secondStore.aiSettings == .default)
    }

    @MainActor
    @Test("live correction timing persists")
    func liveCorrectionTimingPersists() {
        let suiteName = "speakloud.tests.live-correction-timing.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstStore = SettingsStore(defaults: defaults)
        firstStore.liveCorrectionMinimumSeconds = 6
        firstStore.liveCorrectionIntervalSeconds = 12

        let secondStore = SettingsStore(defaults: defaults)

        #expect(secondStore.liveCorrectionMinimumSeconds == 6)
        #expect(secondStore.liveCorrectionIntervalSeconds == 12)
    }

    @MainActor
    @Test("live correction timing clamps invalid values")
    func liveCorrectionTimingClampsInvalidValues() {
        let suiteName = "speakloud.tests.live-correction-timing-clamp.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)
        settingsStore.liveCorrectionMinimumSeconds = 0
        settingsStore.liveCorrectionIntervalSeconds = 120

        #expect(settingsStore.liveCorrectionMinimumSeconds == SettingsStore.liveCorrectionSecondsRange.lowerBound)
        #expect(settingsStore.liveCorrectionIntervalSeconds == SettingsStore.liveCorrectionSecondsRange.upperBound)
    }

    @MainActor
    @Test("invalid transcription model falls back to default")
    func invalidTranscriptionModelFallsBackToDefault() {
        let suiteName = "speakloud.tests.transcription-model-invalid.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("unsupported-model", forKey: "speakloud.transcription-model-id")

        let settingsStore = SettingsStore(defaults: defaults)

        #expect(settingsStore.selectedTranscriptionModelID == TranscriptionModel.defaultModel.id)
        #expect(settingsStore.selectedTranscriptionModel == .defaultModel)
    }

    @Test("transcription model catalog has unique ids")
    func transcriptionModelCatalogHasUniqueIDs() {
        let ids = TranscriptionModel.allSupported.map(\.id)

        #expect(Set(ids).count == ids.count)
        #expect(TranscriptionModel.allSupported.contains(.defaultModel))
        #expect(TranscriptionModel.allSupported.contains(.whisperLargeV3))
        #expect(!ids.contains("whisper-large-v3-turbo"))
    }

    @Test("WhisperKit catalog separates multilingual and English Only models")
    func whisperKitCatalogSeparatesMultilingualAndEnglishOnlyModels() {
        let whisperModels = TranscriptionModel.allSupported.filter { model in
            if case .whisper = model.backend {
                return true
            }
            return false
        }
        let englishOnlyModels = whisperModels.filter(\.isEnglishOnly)
        let multilingualModels = whisperModels.filter { !$0.isEnglishOnly }

        #expect(!whisperModels.isEmpty)
        #expect(!englishOnlyModels.isEmpty)
        #expect(!multilingualModels.isEmpty)
        #expect(englishOnlyModels.allSatisfy { $0.displayName.contains("English Only") })
        #expect(multilingualModels.allSatisfy { !$0.displayName.contains("English Only") })
        #expect(multilingualModels.allSatisfy { $0.detail.contains("multilingual") })
        #expect(TranscriptionModel.allSupported.contains(.whisperSmall))
        #expect(TranscriptionModel.allSupported.contains(.whisperSmallEnglish))
        #expect(TranscriptionModel.allSupported.contains(.whisperLargeV2))
    }

    @Test("dictation languages expose Whisper language codes")
    func dictationLanguagesExposeWhisperLanguageCodes() {
        #expect(DictationLanguage.automatic.whisperLanguageCode == nil)
        #expect(DictationLanguage.german.whisperLanguageCode == "de")
        #expect(DictationLanguage.english.whisperLanguageCode == "en")
        #expect(DictationLanguage.french.whisperLanguageCode == "fr")
        #expect(DictationLanguage.spanish.whisperLanguageCode == "es")
        #expect(DictationLanguage.italian.whisperLanguageCode == "it")
    }
}
