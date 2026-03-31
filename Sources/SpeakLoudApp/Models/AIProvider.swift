import Foundation

enum AIProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case openAI
    case anthropic
    case openRouter
    case ollama
    case lmStudio

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI:
            return "OpenAI"
        case .anthropic:
            return "Anthropic"
        case .openRouter:
            return "OpenRouter"
        case .ollama:
            return "OLLAMA"
        case .lmStudio:
            return "LM Studio"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI:
            return "https://api.openai.com/v1"
        case .anthropic:
            return "https://api.anthropic.com/v1"
        case .openRouter:
            return "https://openrouter.ai/api/v1"
        case .ollama:
            return "http://127.0.0.1:11434/v1"
        case .lmStudio:
            return "http://127.0.0.1:1234/v1"
        }
    }

    var defaultModelName: String {
        switch self {
        case .openAI:
            return "gpt-4.1-mini"
        case .anthropic:
            return "claude-3-7-sonnet-latest"
        case .openRouter:
            return "openai/gpt-4.1-mini"
        case .ollama:
            return "llama3.2"
        case .lmStudio:
            return "local-model"
        }
    }

    var usesOpenAICompatibleAPI: Bool {
        switch self {
        case .anthropic:
            return false
        case .openAI, .openRouter, .ollama, .lmStudio:
            return true
        }
    }
}
