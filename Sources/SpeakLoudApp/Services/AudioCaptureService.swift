import AVFoundation
import Foundation

enum AudioCaptureError: LocalizedError {
    case alreadyRecording
    case notRecording
    case failedToCreateOutputFile
    case writeFailed(Error)

    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "Es laeuft bereits eine Aufnahme."
        case .notRecording:
            return "Aktuell laeuft keine Aufnahme."
        case .failedToCreateOutputFile:
            return "Die temporaere Audio-Datei konnte nicht erstellt werden."
        case .writeFailed(let error):
            return "Audio konnte nicht geschrieben werden: \(error.localizedDescription)"
        }
    }
}

final class AudioCaptureService {
    private let audioEngine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var outputURL: URL?
    private var pendingWriteError: Error?

    private(set) var isRecording = false

    func startRecording() throws {
        guard !isRecording else {
            throw AudioCaptureError.alreadyRecording
        }

        pendingWriteError = nil
        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caf")

        let audioFile = try AVAudioFile(forWriting: outputURL, settings: inputFormat.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 2_048, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            guard pendingWriteError == nil else { return }

            do {
                try audioFile.write(from: buffer)
            } catch {
                pendingWriteError = error
            }
        }

        self.audioFile = audioFile
        self.outputURL = outputURL
        audioEngine.prepare()
        try audioEngine.start()
        isRecording = true
    }

    func stopRecording() throws -> URL {
        guard isRecording else {
            throw AudioCaptureError.notRecording
        }

        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isRecording = false
        audioFile = nil

        if let pendingWriteError {
            self.pendingWriteError = nil
            throw AudioCaptureError.writeFailed(pendingWriteError)
        }

        guard let outputURL else {
            throw AudioCaptureError.failedToCreateOutputFile
        }

        self.outputURL = nil
        return outputURL
    }
}
