import Combine
import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    @Published var aiSettings: AIModelSettings {
        didSet {
            persist(aiSettings)
        }
    }

    private let defaults: UserDefaults
    private let key = "speakloud.ai-settings"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: key),
           let decoded = try? decoder.decode(AIModelSettings.self, from: data) {
            aiSettings = decoded
        } else {
            aiSettings = .default
        }
    }

    func resetProviderDefaults() {
        aiSettings.applyProviderDefaults(for: aiSettings.provider)
    }

    private func persist(_ settings: AIModelSettings) {
        guard let data = try? encoder.encode(settings) else {
            defaults.removeObject(forKey: key)
            return
        }

        defaults.set(data, forKey: key)
    }
}
