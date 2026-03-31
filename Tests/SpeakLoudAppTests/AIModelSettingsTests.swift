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
}
