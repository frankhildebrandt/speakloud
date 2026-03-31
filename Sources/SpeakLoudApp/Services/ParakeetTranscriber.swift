import FluidAudio
import Foundation

actor ParakeetTranscriber {
    private var manager: AsrManager?

    func transcribe(fileAt url: URL) async throws -> String {
        let manager = try await preparedManager()
        let result = try await manager.transcribe(url)
        return result.text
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
