import Foundation

struct LanguageModelFactory: Sendable {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func makeClient(for settings: AIModelSettings) -> LanguageModelClient {
        if settings.provider.usesOpenAICompatibleAPI {
            return OpenAICompatibleClient(provider: settings.provider, settings: settings, session: session)
        }

        return AnthropicClient(settings: settings, session: session)
    }
}
