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
        case base
        case small
        case medium
        case largeV3 = "large-v3"
        case largeV3Turbo = "large-v3-turbo"
    }

    let id: String
    let displayName: String
    let detail: String
    let backend: Backend
    let downloadNote: String

    static let parakeetTDT06BV3 = TranscriptionModel(
        id: "parakeet-tdt-0.6b-v3",
        displayName: "Parakeet TDT 0.6B v3",
        detail: "Multilinguales FluidAudio/Parakeet-Modell mit automatischer Spracherkennung.",
        backend: .parakeet(.tdt06BV3),
        downloadNote: "Wird ueber FluidAudio von Hugging Face geladen und lokal gecacht."
    )

    static let whisperTiny = whisper(.tiny, displayName: "Whisper Tiny")
    static let whisperBase = whisper(.base, displayName: "Whisper Base")
    static let whisperSmall = whisper(.small, displayName: "Whisper Small")
    static let whisperMedium = whisper(.medium, displayName: "Whisper Medium")
    static let whisperLargeV3 = whisper(.largeV3, displayName: "Whisper Large v3")
    static let whisperLargeV3Turbo = whisper(
        .largeV3Turbo,
        displayName: "Whisper Large v3 Turbo",
        detail: "Schnellere Large-v3-Variante mit WhisperKit/Core ML fuer Apple Silicon."
    )

    static let allSupported: [TranscriptionModel] = [
        .parakeetTDT06BV3,
        .whisperTiny,
        .whisperBase,
        .whisperSmall,
        .whisperMedium,
        .whisperLargeV3,
        .whisperLargeV3Turbo
    ]

    static let defaultModel = parakeetTDT06BV3

    static func model(for id: String) -> TranscriptionModel? {
        allSupported.first { $0.id == id }
    }

    private static func whisper(
        _ variant: WhisperVariant,
        displayName: String,
        detail: String = "Lokales WhisperKit/Core-ML-Modell fuer Apple Silicon."
    ) -> TranscriptionModel {
        TranscriptionModel(
            id: "whisper-\(variant.rawValue)",
            displayName: displayName,
            detail: detail,
            backend: .whisper(variant),
            downloadNote: "Wird beim ersten Laden ueber WhisperKit heruntergeladen und lokal gecacht."
        )
    }
}
