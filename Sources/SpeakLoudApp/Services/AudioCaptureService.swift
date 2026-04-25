import AVFoundation
import Foundation

enum AudioCaptureError: LocalizedError {
    case alreadyRecording
    case notRecording
    case failedToCopyBuffer

    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "Es laeuft bereits eine Aufnahme."
        case .notRecording:
            return "Aktuell laeuft keine Aufnahme."
        case .failedToCopyBuffer:
            return "Der Audio-Buffer konnte nicht fuer die Transkription vorbereitet werden."
        }
    }
}

struct CapturedAudioBuffer: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    let level: Float
}

final class AudioCaptureService {
    private let audioEngine = AVAudioEngine()
    private var pendingCaptureError: AudioCaptureError?

    private(set) var isRecording = false

    func startRecording(onBuffer: @escaping @Sendable (CapturedAudioBuffer) -> Void) throws {
        guard !isRecording else {
            throw AudioCaptureError.alreadyRecording
        }

        pendingCaptureError = nil
        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 2_048, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            guard pendingCaptureError == nil else { return }

            guard let bufferCopy = Self.copyBuffer(buffer) else {
                pendingCaptureError = .failedToCopyBuffer
                return
            }

            onBuffer(CapturedAudioBuffer(buffer: bufferCopy, level: Self.rmsLevel(for: buffer)))
        }

        audioEngine.prepare()
        try audioEngine.start()
        isRecording = true
    }

    func stopRecording() throws {
        guard isRecording else {
            throw AudioCaptureError.notRecording
        }

        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isRecording = false

        if let pendingCaptureError {
            self.pendingCaptureError = nil
            throw pendingCaptureError
        }
    }

    private static func copyBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else {
            return nil
        }

        copy.frameLength = buffer.frameLength

        let sourceBuffers = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        let destinationBuffers = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)

        for index in 0..<sourceBuffers.count {
            guard
                let sourceData = sourceBuffers[index].mData,
                let destinationData = destinationBuffers[index].mData
            else {
                return nil
            }

            memcpy(destinationData, sourceData, Int(sourceBuffers[index].mDataByteSize))
            destinationBuffers[index].mDataByteSize = sourceBuffers[index].mDataByteSize
        }

        return copy
    }

    private static func rmsLevel(for buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else {
            return 0
        }

        let channelCount = Int(buffer.format.channelCount)
        let frameCount = Int(buffer.frameLength)
        guard channelCount > 0, frameCount > 0 else {
            return 0
        }

        var squareSum: Float = 0
        for channel in 0..<channelCount {
            let samples = channelData[channel]
            for frame in 0..<frameCount {
                let sample = samples[frame]
                squareSum += sample * sample
            }
        }

        let rms = sqrt(squareSum / Float(channelCount * frameCount))
        return min(max(rms * 8, 0), 1)
    }
}
