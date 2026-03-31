import Foundation

struct LLMMessage: Codable, Sendable {
    let role: String
    let content: String
}

protocol LanguageModelClient: Sendable {
    func refine(text: String, instructions: String) async throws -> String
}

enum LanguageModelError: LocalizedError {
    case invalidBaseURL
    case missingAPIKey
    case unsupportedResponse
    case serviceError(String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "Die konfigurierte Model-URL ist ungueltig."
        case .missingAPIKey:
            return "Fuer den ausgewaehlten Provider fehlt der API-Key."
        case .unsupportedResponse:
            return "Die Antwort des AI-Providers konnte nicht gelesen werden."
        case .serviceError(let message):
            return message
        }
    }
}

struct OpenAICompatibleClient: LanguageModelClient {
    private struct ChatRequest: Codable {
        let model: String
        let messages: [LLMMessage]
        let temperature: Double
    }

    private struct ChatResponse: Codable {
        struct Choice: Codable {
            struct Message: Codable {
                let content: String
            }

            let message: Message
        }

        let choices: [Choice]
    }

    let provider: AIProvider
    let settings: AIModelSettings
    let session: URLSession

    func refine(text: String, instructions: String) async throws -> String {
        guard let baseURL = settings.sanitizedBaseURL else {
            throw LanguageModelError.invalidBaseURL
        }

        if provider != .ollama && provider != .lmStudio && settings.trimmedAPIKey.isEmpty {
            throw LanguageModelError.missingAPIKey
        }

        let endpoint = baseURL.appending(path: "chat/completions")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if !settings.trimmedAPIKey.isEmpty {
            request.setValue("Bearer \(settings.trimmedAPIKey)", forHTTPHeaderField: "Authorization")
        }

        if provider == .openRouter {
            request.setValue("https://github.com/frankhildebrandt/speakloud", forHTTPHeaderField: "HTTP-Referer")
            request.setValue("SpeakLoud", forHTTPHeaderField: "X-Title")
        }

        let payload = ChatRequest(
            model: settings.modelName,
            messages: [
                LLMMessage(role: "system", content: instructions),
                LLMMessage(role: "user", content: text)
            ],
            temperature: 0.1
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines),
              !content.isEmpty else {
            throw LanguageModelError.unsupportedResponse
        }

        return content
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw LanguageModelError.serviceError(text)
        }
    }
}

struct AnthropicClient: LanguageModelClient {
    private struct RequestBody: Codable {
        let model: String
        let system: String
        let max_tokens: Int
        let messages: [LLMMessage]
    }

    private struct ResponseBody: Codable {
        struct ContentBlock: Codable {
            let type: String
            let text: String?
        }

        let content: [ContentBlock]
    }

    let settings: AIModelSettings
    let session: URLSession

    func refine(text: String, instructions: String) async throws -> String {
        guard let baseURL = settings.sanitizedBaseURL else {
            throw LanguageModelError.invalidBaseURL
        }

        guard !settings.trimmedAPIKey.isEmpty else {
            throw LanguageModelError.missingAPIKey
        }

        let endpoint = baseURL.appending(path: "messages")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(settings.trimmedAPIKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let payload = RequestBody(
            model: settings.modelName,
            system: instructions,
            max_tokens: 1024,
            messages: [LLMMessage(role: "user", content: text)]
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
        let refinedText = decoded.content
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !refinedText.isEmpty else {
            throw LanguageModelError.unsupportedResponse
        }

        return refinedText
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw LanguageModelError.serviceError(text)
        }
    }
}
