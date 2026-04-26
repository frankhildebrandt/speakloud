import FluidAudio
import Foundation

actor ParakeetTranscriber: LocalTranscriber {
    private var manager: AsrManager?

    func preload() async throws {
        _ = try await preparedManager()
    }

    func transcribe(fileAt url: URL) async throws -> String {
        let manager = try await preparedManager()
        let result = try await manager.transcribe(url)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func transcribe(samples: [Float], language _: DictationLanguage) async throws -> String {
        guard !samples.isEmpty else {
            return ""
        }

        let manager = try await preparedManager()
        let result = try await manager.transcribe(samples, source: .microphone)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func preparedManager() async throws -> AsrManager {
        if let manager {
            return manager
        }

        let models = try await AsrModels.downloadAndLoad(version: .v3)
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        self.manager = manager
        return manager
    }
}
