import AVFoundation
import Foundation

enum AudioCaptureError: LocalizedError {
    case alreadyRecording
    case notRecording
    case failedToCopyBuffer
    case failedToSelectInputDevice

    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "Es laeuft bereits eine Aufnahme."
        case .notRecording:
            return "Aktuell laeuft keine Aufnahme."
        case .failedToCopyBuffer:
            return "Der Audio-Buffer konnte nicht fuer die Transkription vorbereitet werden."
        case .failedToSelectInputDevice:
            return "Das ausgewaehlte Mikrofon konnte nicht aktiviert werden."
        }
    }
}

struct CapturedAudioBuffer: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    let level: Float
}

final class AudioCaptureService {
    private let audioEngine = AVAudioEngine()
    private let captureQueue = DispatchQueue(label: "com.stackriot.speakloud.audio-capture")
    private var captureSession: AVCaptureSession?
    private var captureDelegate: CaptureSampleDelegate?
    private var pendingCaptureError: AudioCaptureError?

    private(set) var isRecording = false

    func startRecording(
        selectedDeviceUID: String?,
        onBuffer: @escaping @Sendable (CapturedAudioBuffer) -> Void
    ) throws {
        guard !isRecording else {
            throw AudioCaptureError.alreadyRecording
        }

        pendingCaptureError = nil
        if let selectedDeviceUID {
            try startCaptureSession(deviceUID: selectedDeviceUID, onBuffer: onBuffer)
        } else {
            try startAudioEngine(onBuffer: onBuffer)
        }
        isRecording = true
    }

    func stopRecording() throws {
        guard isRecording else {
            throw AudioCaptureError.notRecording
        }

        captureSession?.stopRunning()
        captureSession = nil
        captureDelegate = nil
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isRecording = false

        if let pendingCaptureError {
            self.pendingCaptureError = nil
            throw pendingCaptureError
        }
    }

    private func startAudioEngine(onBuffer: @escaping @Sendable (CapturedAudioBuffer) -> Void) throws {
        audioEngine.reset()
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
    }

    private func startCaptureSession(
        deviceUID: String,
        onBuffer: @escaping @Sendable (CapturedAudioBuffer) -> Void
    ) throws {
        guard let device = AudioDeviceManager.audioDevice(uniqueID: deviceUID) else {
            throw AudioCaptureError.failedToSelectInputDevice
        }

        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureAudioDataOutput()
        let delegate = CaptureSampleDelegate(onBuffer: onBuffer)
        output.setSampleBufferDelegate(delegate, queue: captureQueue)

        let session = AVCaptureSession()
        guard session.canAddInput(input), session.canAddOutput(output) else {
            throw AudioCaptureError.failedToSelectInputDevice
        }

        session.addInput(input)
        session.addOutput(output)
        captureDelegate = delegate
        captureSession = session
        session.startRunning()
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

    private final class CaptureSampleDelegate: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate {
        private let onBuffer: @Sendable (CapturedAudioBuffer) -> Void

        init(onBuffer: @escaping @Sendable (CapturedAudioBuffer) -> Void) {
            self.onBuffer = onBuffer
        }

        func captureOutput(
            _ output: AVCaptureOutput,
            didOutput sampleBuffer: CMSampleBuffer,
            from connection: AVCaptureConnection
        ) {
            guard let pcmBuffer = Self.makePCMBuffer(from: sampleBuffer) else {
                return
            }

            onBuffer(CapturedAudioBuffer(buffer: pcmBuffer, level: AudioCaptureService.rmsLevel(for: pcmBuffer)))
        }

        private static func makePCMBuffer(from sampleBuffer: CMSampleBuffer) -> AVAudioPCMBuffer? {
            guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer),
                  let streamDescription = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
                return nil
            }

            let audioFormat = AVAudioFormat(streamDescription: streamDescription)
            guard let audioFormat else {
                return nil
            }

            let frameCount = AVAudioFrameCount(CMSampleBufferGetNumSamples(sampleBuffer))
            guard let pcmBuffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frameCount) else {
                return nil
            }
            pcmBuffer.frameLength = frameCount

            var blockBuffer: CMBlockBuffer?
            var audioBufferList = AudioBufferList()
            let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
                sampleBuffer,
                bufferListSizeNeededOut: nil,
                bufferListOut: &audioBufferList,
                bufferListSize: MemoryLayout<AudioBufferList>.size,
                blockBufferAllocator: kCFAllocatorDefault,
                blockBufferMemoryAllocator: kCFAllocatorDefault,
                flags: 0,
                blockBufferOut: &blockBuffer
            )

            guard status == noErr else {
                return nil
            }

            let sourceBuffers = UnsafeMutableAudioBufferListPointer(&audioBufferList)
            let destinationBuffers = UnsafeMutableAudioBufferListPointer(pcmBuffer.mutableAudioBufferList)
            guard sourceBuffers.count == destinationBuffers.count else {
                return nil
            }

            for index in 0..<sourceBuffers.count {
                guard let sourceData = sourceBuffers[index].mData,
                      let destinationData = destinationBuffers[index].mData else {
                    return nil
                }

                memcpy(destinationData, sourceData, Int(sourceBuffers[index].mDataByteSize))
                destinationBuffers[index].mDataByteSize = sourceBuffers[index].mDataByteSize
            }

            return pcmBuffer
        }
    }
}
