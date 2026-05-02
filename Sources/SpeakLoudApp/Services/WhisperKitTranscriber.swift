import Foundation
import WhisperKit

extension WhisperKit: @retroactive @unchecked Sendable {}

actor WhisperKitTranscriber: LocalTranscriber {
    private let variant: TranscriptionModel.WhisperVariant
    private var whisperKit: WhisperKit?
    private var preparationTask: Task<Void, Error>?

    init(variant: TranscriptionModel.WhisperVariant) {
        self.variant = variant
    }

    func preload() async throws {
        try await ensurePrepared()
    }

    func transcribe(samples: [Float], language: DictationLanguage) async throws -> String {
        guard !samples.isEmpty else {
            return ""
        }

        let whisperKit = try await preparedWhisperKit()
        let results = try await whisperKit.transcribe(
            audioArray: samples,
            decodeOptions: decodingOptions(for: language)
        )
        return results
            .map(\.text)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func preparedWhisperKit() async throws -> WhisperKit {
        try await ensurePrepared()
        guard let whisperKit else {
            throw WhisperKitTranscriberError.notPrepared
        }
        return whisperKit
    }

    private func decodingOptions(for language: DictationLanguage) -> DecodingOptions {
        if variant.isEnglishOnly {
            return DecodingOptions(language: "en")
        }

        return DecodingOptions(
            language: language.whisperLanguageCode,
            detectLanguage: language == .automatic
        )
    }

    private func ensurePrepared() async throws {
        if whisperKit != nil {
            return
        }

        if let preparationTask {
            try await preparationTask.value
            return
        }

        let preparationTask = Task { [self] in
            let config = WhisperKitConfig(model: variant.rawValue)
            whisperKit = try await WhisperKit(config)
        }
        self.preparationTask = preparationTask

        do {
            try await preparationTask.value
            self.preparationTask = nil
        } catch {
            self.preparationTask = nil
            throw error
        }
    }
}

private enum WhisperKitTranscriberError: LocalizedError {
    case notPrepared

    var errorDescription: String? {
        switch self {
        case .notPrepared:
            return "Das Whisper-Modell ist noch nicht vorbereitet."
        }
    }
}
