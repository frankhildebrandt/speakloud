import Foundation

struct AIModelSettings: Codable, Equatable, Sendable {
    var provider: AIProvider
    var modelName: String
    var baseURL: String
    var apiKey: String
    var systemPrompt: String
    var postProcessingEnabled: Bool

    static let `default` = AIModelSettings(
        provider: .openAI,
        modelName: AIProvider.openAI.defaultModelName,
        baseURL: AIProvider.openAI.defaultBaseURL,
        apiKey: "",
        systemPrompt: "Polish dictation text without changing its meaning. Keep the user's language and punctuation natural.",
        postProcessingEnabled: false
    )

    var trimmedAPIKey: String {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var sanitizedBaseURL: URL? {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    var canUseRemoteProvider: Bool {
        switch provider {
        case .ollama, .lmStudio:
            return sanitizedBaseURL != nil
        case .openAI, .anthropic, .openRouter:
            return sanitizedBaseURL != nil && !trimmedAPIKey.isEmpty
        }
    }

    mutating func applyProviderDefaults(for provider: AIProvider) {
        self.provider = provider
        modelName = provider.defaultModelName
        baseURL = provider.defaultBaseURL
    }
}
