import AVFoundation
import FluidAudio
import Foundation

enum ParakeetStreamingTranscriberError: LocalizedError {
    case notPrepared

    var errorDescription: String? {
        switch self {
        case .notPrepared:
            return "Die Live-Transkription ist noch nicht vorbereitet."
        }
    }
}

actor ParakeetStreamingTranscriber {
    private var manager: StreamingEouAsrManager?
    private var preparationTask: Task<Void, Error>?

    func preload() async throws {
        try await ensurePrepared()
    }

    func prepare(
        onPartialTranscript: @escaping @Sendable (String) -> Void,
        onEndOfUtterance: @escaping @Sendable (String) -> Void
    ) async throws {
        try await ensurePrepared()
        guard let manager else {
            throw ParakeetStreamingTranscriberError.notPrepared
        }

        await manager.reset()
        await manager.setPartialTranscriptCallback(onPartialTranscript)
        await manager.setEouCallback(onEndOfUtterance)
    }

    func process(_ buffer: sending AVAudioPCMBuffer) async throws {
        guard let manager else {
            throw ParakeetStreamingTranscriberError.notPrepared
        }

        try await manager.appendAudio(buffer)
        try await manager.processBufferedAudio()
    }

    func finish() async throws -> String {
        guard let manager else {
            throw ParakeetStreamingTranscriberError.notPrepared
        }

        let transcript = try await manager.finish()
        await manager.reset()
        return transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func reset() async {
        await manager?.reset()
    }

    private func ensurePrepared() async throws {
        if manager != nil {
            return
        }

        if let preparationTask {
            try await preparationTask.value
            return
        }

        let preparationTask = Task { [self] in
            try await loadManagerIfNeeded()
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

    private func loadManagerIfNeeded() async throws {
        guard manager == nil else {
            return
        }

        let manager = StreamingEouAsrManager(chunkSize: .ms160, eouDebounceMs: 5_000)
        try await manager.loadModelsFromHuggingFace()
        self.manager = manager
    }
}
