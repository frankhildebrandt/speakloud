import AVFoundation
import ApplicationServices
import Combine
import Foundation

@MainActor
final class PermissionsManager: ObservableObject {
    @Published private(set) var hasMicrophoneAccess = false
    @Published private(set) var hasAccessibilityAccess = false

    init() {
        refreshStatuses()
    }

    func refreshStatuses() {
        hasMicrophoneAccess = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        hasAccessibilityAccess = AXIsProcessTrusted()
    }

    func requestMicrophoneAccess() async {
        let granted = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }

        hasMicrophoneAccess = granted
    }

    func requestAccessibilityAccess() {
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: true] as CFDictionary
        hasAccessibilityAccess = AXIsProcessTrustedWithOptions(options)
    }
}
