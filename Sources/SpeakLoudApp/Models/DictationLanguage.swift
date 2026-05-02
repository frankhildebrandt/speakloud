import Foundation

enum DictationLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic
    case german
    case english
    case french
    case spanish
    case italian

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .automatic:
            return "Automatisch"
        case .german:
            return "Deutsch"
        case .english:
            return "Englisch"
        case .french:
            return "Franzoesisch"
        case .spanish:
            return "Spanisch"
        case .italian:
            return "Italienisch"
        }
    }

    var whisperLanguageCode: String? {
        switch self {
        case .automatic:
            return nil
        case .german:
            return "de"
        case .english:
            return "en"
        case .french:
            return "fr"
        case .spanish:
            return "es"
        case .italian:
            return "it"
        }
    }

    var refinementInstruction: String? {
        switch self {
        case .automatic:
            return nil
        case .german:
            return "Keep the final text in German."
        case .english:
            return "Keep the final text in English."
        case .french:
            return "Keep the final text in French."
        case .spanish:
            return "Keep the final text in Spanish."
        case .italian:
            return "Keep the final text in Italian."
        }
    }
}
