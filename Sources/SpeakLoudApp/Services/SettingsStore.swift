import Combine
import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    @Published var aiSettings: AIModelSettings {
        didSet {
            persist(aiSettings)
        }
    }

    @Published var dictationLanguage: DictationLanguage {
        didSet {
            defaults.set(dictationLanguage.rawValue, forKey: dictationLanguageKey)
        }
    }

    @Published var selectedMicrophoneID: String? {
        didSet {
            if let selectedMicrophoneID {
                defaults.set(selectedMicrophoneID, forKey: selectedMicrophoneIDKey)
            } else {
                defaults.removeObject(forKey: selectedMicrophoneIDKey)
            }
        }
    }

    @Published var selectedTranscriptionModelID: String {
        didSet {
            guard TranscriptionModel.model(for: selectedTranscriptionModelID) != nil else {
                selectedTranscriptionModelID = TranscriptionModel.defaultModel.id
                return
            }

            defaults.set(selectedTranscriptionModelID, forKey: selectedTranscriptionModelIDKey)
        }
    }

    @Published var liveCorrectionMinimumSeconds: Int {
        didSet {
            let clampedSeconds = Self.clampedLiveCorrectionSeconds(liveCorrectionMinimumSeconds)
            if liveCorrectionMinimumSeconds != clampedSeconds {
                liveCorrectionMinimumSeconds = clampedSeconds
                return
            }

            defaults.set(liveCorrectionMinimumSeconds, forKey: liveCorrectionMinimumSecondsKey)
        }
    }

    @Published var liveCorrectionIntervalSeconds: Int {
        didSet {
            let clampedSeconds = Self.clampedLiveCorrectionSeconds(liveCorrectionIntervalSeconds)
            if liveCorrectionIntervalSeconds != clampedSeconds {
                liveCorrectionIntervalSeconds = clampedSeconds
                return
            }

            defaults.set(liveCorrectionIntervalSeconds, forKey: liveCorrectionIntervalSecondsKey)
        }
    }

    @Published private(set) var refinementPrompts: [RefinementPrompt] {
        didSet {
            persist(refinementPrompts)
        }
    }

    @Published private(set) var activeRefinementPromptID: RefinementPrompt.ID {
        didSet {
            defaults.set(activeRefinementPromptID.uuidString, forKey: activeRefinementPromptIDKey)
        }
    }

    private let defaults: UserDefaults
    private let aiSettingsKey = "speakloud.ai-settings"
    private let dictationLanguageKey = "speakloud.dictation-language"
    private let selectedMicrophoneIDKey = "speakloud.selected-microphone-id"
    private let selectedTranscriptionModelIDKey = "speakloud.transcription-model-id"
    private let liveCorrectionMinimumSecondsKey = "speakloud.live-correction-minimum-seconds"
    private let liveCorrectionIntervalSecondsKey = "speakloud.live-correction-interval-seconds"
    private let refinementPromptsKey = "speakloud.refinement-prompts"
    private let activeRefinementPromptIDKey = "speakloud.active-refinement-prompt-id"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private static let defaultLiveCorrectionMinimumSeconds = 4
    private static let defaultLiveCorrectionIntervalSeconds = 8
    static let liveCorrectionSecondsRange = 1...60

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let initialAISettings: AIModelSettings
        if let data = defaults.data(forKey: aiSettingsKey),
           let decoded = try? decoder.decode(AIModelSettings.self, from: data) {
            initialAISettings = decoded
        } else {
            initialAISettings = .default
        }
        aiSettings = initialAISettings

        if let rawLanguage = defaults.string(forKey: dictationLanguageKey),
           let decodedLanguage = DictationLanguage(rawValue: rawLanguage) {
            dictationLanguage = decodedLanguage
        } else {
            dictationLanguage = .automatic
        }

        selectedMicrophoneID = defaults.string(forKey: selectedMicrophoneIDKey)

        if let rawModelID = defaults.string(forKey: selectedTranscriptionModelIDKey),
           TranscriptionModel.model(for: rawModelID) != nil {
            selectedTranscriptionModelID = rawModelID
        } else {
            selectedTranscriptionModelID = TranscriptionModel.defaultModel.id
        }

        let persistedMinimumSeconds = defaults.integer(forKey: liveCorrectionMinimumSecondsKey)
        liveCorrectionMinimumSeconds = Self.clampedLiveCorrectionSeconds(
            persistedMinimumSeconds > 0 ? persistedMinimumSeconds : Self.defaultLiveCorrectionMinimumSeconds
        )

        let persistedIntervalSeconds = defaults.integer(forKey: liveCorrectionIntervalSecondsKey)
        liveCorrectionIntervalSeconds = Self.clampedLiveCorrectionSeconds(
            persistedIntervalSeconds > 0 ? persistedIntervalSeconds : Self.defaultLiveCorrectionIntervalSeconds
        )

        let initialRefinementPrompts: [RefinementPrompt]
        if let data = defaults.data(forKey: refinementPromptsKey),
           let decoded = try? decoder.decode([RefinementPrompt].self, from: data),
           !decoded.isEmpty {
            initialRefinementPrompts = decoded
        } else {
            initialRefinementPrompts = Self.migratedPrompts(from: initialAISettings)
        }
        refinementPrompts = initialRefinementPrompts

        if let rawID = defaults.string(forKey: activeRefinementPromptIDKey),
           let decodedID = UUID(uuidString: rawID),
           initialRefinementPrompts.contains(where: { $0.id == decodedID }) {
            activeRefinementPromptID = decodedID
        } else {
            activeRefinementPromptID = initialRefinementPrompts[0].id
        }
    }

    var activeRefinementPrompt: RefinementPrompt {
        refinementPrompts.first { $0.id == activeRefinementPromptID } ?? refinementPrompts[0]
    }

    var activeRefinementPromptContent: String {
        activeRefinementPrompt.content
    }

    var selectedTranscriptionModel: TranscriptionModel {
        TranscriptionModel.model(for: selectedTranscriptionModelID) ?? .defaultModel
    }

    private static func clampedLiveCorrectionSeconds(_ seconds: Int) -> Int {
        min(max(seconds, liveCorrectionSecondsRange.lowerBound), liveCorrectionSecondsRange.upperBound)
    }

    func resetProviderDefaults() {
        aiSettings.applyProviderDefaults(for: aiSettings.provider)
    }

    @discardableResult
    func addRefinementPrompt() -> RefinementPrompt.ID {
        let prompt = RefinementPrompt(
            name: uniquePromptName(base: "Neuer Prompt"),
            content: RefinementPrompt.defaultPrompt.content
        )
        refinementPrompts.append(prompt)
        activeRefinementPromptID = prompt.id
        return prompt.id
    }

    @discardableResult
    func duplicateRefinementPrompt(_ id: RefinementPrompt.ID) -> RefinementPrompt.ID? {
        guard let source = refinementPrompts.first(where: { $0.id == id }) else {
            return nil
        }

        let prompt = RefinementPrompt(
            name: uniquePromptName(base: "\(source.name) Kopie"),
            content: source.content
        )
        refinementPrompts.append(prompt)
        activeRefinementPromptID = prompt.id
        return prompt.id
    }

    func updateRefinementPrompt(_ prompt: RefinementPrompt) {
        guard let index = refinementPrompts.firstIndex(where: { $0.id == prompt.id }) else {
            return
        }

        let original = refinementPrompts[index]
        refinementPrompts[index] = RefinementPrompt(
            id: original.id,
            name: prompt.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? original.name : prompt.name,
            content: prompt.content,
            isBuiltIn: original.isBuiltIn
        )
    }

    func selectRefinementPrompt(_ id: RefinementPrompt.ID) {
        guard refinementPrompts.contains(where: { $0.id == id }) else {
            return
        }

        activeRefinementPromptID = id
    }

    func deleteRefinementPrompt(_ id: RefinementPrompt.ID) {
        guard refinementPrompts.count > 1,
              let index = refinementPrompts.firstIndex(where: { $0.id == id }),
              !refinementPrompts[index].isBuiltIn else {
            return
        }

        refinementPrompts.remove(at: index)

        if activeRefinementPromptID == id {
            activeRefinementPromptID = refinementPrompts[0].id
        }
    }

    private func persist(_ settings: AIModelSettings) {
        guard let data = try? encoder.encode(settings) else {
            defaults.removeObject(forKey: aiSettingsKey)
            return
        }

        defaults.set(data, forKey: aiSettingsKey)
    }

    private func persist(_ prompts: [RefinementPrompt]) {
        guard let data = try? encoder.encode(prompts) else {
            defaults.removeObject(forKey: refinementPromptsKey)
            return
        }

        defaults.set(data, forKey: refinementPromptsKey)
    }

    private func uniquePromptName(base: String) -> String {
        let existingNames = Set(refinementPrompts.map(\.name))
        guard existingNames.contains(base) else {
            return base
        }

        var suffix = 2
        while existingNames.contains("\(base) \(suffix)") {
            suffix += 1
        }
        return "\(base) \(suffix)"
    }

    private static func migratedPrompts(from settings: AIModelSettings) -> [RefinementPrompt] {
        let trimmedPrompt = settings.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty,
              trimmedPrompt != RefinementPrompt.defaultPrompt.content else {
            return [.defaultPrompt]
        }

        let migratedPrompt = RefinementPrompt(
            name: "Migrierter Prompt",
            content: settings.systemPrompt
        )
        return [migratedPrompt, .defaultPrompt]
    }
}
