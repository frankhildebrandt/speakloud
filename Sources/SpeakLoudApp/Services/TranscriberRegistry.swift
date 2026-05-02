import Foundation

protocol LocalTranscriber: Sendable {
    func preload() async throws
    func transcribe(samples: [Float], language: DictationLanguage) async throws -> String
}

actor TranscriberRegistry {
    private var cachedTranscribers: [String: any LocalTranscriber] = [:]

    func preload(model: TranscriptionModel) async throws {
        try await transcriber(for: model).preload()
    }

    func transcribe(samples: [Float], model: TranscriptionModel, language: DictationLanguage) async throws -> String {
        try await transcriber(for: model).transcribe(samples: samples, language: language)
    }

    private func transcriber(for model: TranscriptionModel) -> any LocalTranscriber {
        if let cachedTranscriber = cachedTranscribers[model.id] {
            return cachedTranscriber
        }

        let transcriber = makeTranscriber(for: model)
        cachedTranscribers[model.id] = transcriber
        return transcriber
    }

    private func makeTranscriber(for model: TranscriptionModel) -> any LocalTranscriber {
        switch model.backend {
        case .parakeet:
            return ParakeetTranscriber()
        case .whisper(let variant):
            return WhisperKitTranscriber(variant: variant)
        }
    }
}
