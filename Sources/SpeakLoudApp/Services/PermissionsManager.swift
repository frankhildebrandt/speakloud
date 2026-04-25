import AVFoundation
import ApplicationServices
import Combine
import Foundation

@MainActor
final class PermissionsManager: ObservableObject {
    @Published private(set) var hasMicrophoneAccess = false
    @Published private(set) var hasAccessibilityAccess = false

    var canRequestPrivacyPermissions: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    var appBundleRequiredMessage: String {
        "Bitte starte SpeakLoud als .app-Bundle, damit macOS die Mikrofon-Permission anzeigen kann. Nutze lokal `make run` statt `swift run SpeakLoudApp`."
    }

    init() {
        refreshStatuses()
    }

    func refreshStatuses() {
        hasMicrophoneAccess = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        hasAccessibilityAccess = AXIsProcessTrusted()
    }

    func requestMicrophoneAccess() async -> Bool {
        guard canRequestPrivacyPermissions else {
            return hasMicrophoneAccess
        }

        let granted = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }

        hasMicrophoneAccess = granted
        return granted
    }

    func requestAccessibilityAccess() {
        guard canRequestPrivacyPermissions else {
            refreshStatuses()
            return
        }

        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: true] as CFDictionary
        hasAccessibilityAccess = AXIsProcessTrustedWithOptions(options)
    }
}
