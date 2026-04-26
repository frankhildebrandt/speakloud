import Foundation

struct TranscriptionModel: Identifiable, Equatable, Sendable {
    enum Backend: Equatable, Sendable {
        case parakeet(ParakeetVariant)
        case whisper(WhisperVariant)
    }

    enum ParakeetVariant: String, Equatable, Sendable {
        case tdt06BV3 = "tdt-0.6b-v3"
    }

    enum WhisperVariant: String, Equatable, Sendable {
        case tiny
        case tinyEn = "tiny.en"
        case base
        case baseEn = "base.en"
        case small
        case smallEn = "small.en"
        case medium
        case mediumEn = "medium.en"
        case large
        case largeV2 = "large-v2"
        case largeV3 = "large-v3"

        var isEnglishOnly: Bool {
            switch self {
            case .tinyEn, .baseEn, .smallEn, .mediumEn:
                return true
            case .tiny, .base, .small, .medium, .large, .largeV2, .largeV3:
                return false
            }
        }
    }

    let id: String
    let displayName: String
    let detail: String
    let backend: Backend
    let downloadNote: String
    let isEnglishOnly: Bool

    static let parakeetTDT06BV3 = TranscriptionModel(
        id: "parakeet-tdt-0.6b-v3",
        displayName: "Parakeet TDT 0.6B v3",
        detail: "Multilinguales FluidAudio/Parakeet-Modell mit automatischer Spracherkennung.",
        backend: .parakeet(.tdt06BV3),
        downloadNote: "Wird ueber FluidAudio von Hugging Face geladen und lokal gecacht.",
        isEnglishOnly: false
    )

    static let whisperTiny = whisper(.tiny, displayName: "Whisper Tiny")
    static let whisperTinyEnglish = whisper(.tinyEn, displayName: "Whisper Tiny (English Only)")
    static let whisperBase = whisper(.base, displayName: "Whisper Base")
    static let whisperBaseEnglish = whisper(.baseEn, displayName: "Whisper Base (English Only)")
    static let whisperSmall = whisper(.small, displayName: "Whisper Small")
    static let whisperSmallEnglish = whisper(.smallEn, displayName: "Whisper Small (English Only)")
    static let whisperMedium = whisper(.medium, displayName: "Whisper Medium")
    static let whisperMediumEnglish = whisper(.mediumEn, displayName: "Whisper Medium (English Only)")
    static let whisperLarge = whisper(.large, displayName: "Whisper Large")
    static let whisperLargeV2 = whisper(.largeV2, displayName: "Whisper Large v2")
    static let whisperLargeV3 = whisper(.largeV3, displayName: "Whisper Large v3")

    static let allSupported: [TranscriptionModel] = [
        .parakeetTDT06BV3,
        .whisperTiny,
        .whisperTinyEnglish,
        .whisperBase,
        .whisperBaseEnglish,
        .whisperSmall,
        .whisperSmallEnglish,
        .whisperMedium,
        .whisperMediumEnglish,
        .whisperLarge,
        .whisperLargeV2,
        .whisperLargeV3
    ]

    static let defaultModel = parakeetTDT06BV3

    static func model(for id: String) -> TranscriptionModel? {
        allSupported.first { $0.id == id }
    }

    private static func whisper(
        _ variant: WhisperVariant,
        displayName: String,
        detail: String? = nil
    ) -> TranscriptionModel {
        let isEnglishOnly = variant.isEnglishOnly
        return TranscriptionModel(
            id: "whisper-\(variant.rawValue)",
            displayName: displayName,
            detail: detail ?? (isEnglishOnly
                ? "Lokales English-Only-WhisperKit/Core-ML-Modell fuer Apple Silicon."
                : "Lokales multilinguales WhisperKit/Core-ML-Modell fuer Apple Silicon."),
            backend: .whisper(variant),
            downloadNote: isEnglishOnly
                ? "Wird beim ersten Laden ueber WhisperKit heruntergeladen und lokal gecacht. Fuer andere Sprachen bitte ein mehrsprachiges Modell verwenden."
                : "Wird beim ersten Laden ueber WhisperKit heruntergeladen und lokal gecacht. Unterstuetzt automatische Spracherkennung und die ausgewaehlte Diktatsprache.",
            isEnglishOnly: isEnglishOnly
        )
    }
}
