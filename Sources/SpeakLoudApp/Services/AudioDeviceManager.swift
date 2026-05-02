import AVFoundation
import Foundation

struct AudioInputDevice: Equatable, Identifiable, Sendable {
    var id: String { uid }

    let uid: String
    let name: String
    let isDefault: Bool

    var persistentID: String {
        uid
    }
}

final class AudioDeviceManager: ObservableObject {
    @Published private(set) var inputDevices: [AudioInputDevice] = []

    init() {}

    func refresh() {
        inputDevices = Self.audioDevices()
            .map { device in
                AudioInputDevice(
                    uid: device.uniqueID,
                    name: device.localizedName,
                    isDefault: false
                )
            }
            .sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }

    func deviceUID(for persistentID: String?) -> String? {
        guard let persistentID,
              let device = inputDevices.first(where: { $0.persistentID == persistentID }) else {
            return nil
        }

        return device.uid
    }

    static func audioDevice(uniqueID: String) -> AVCaptureDevice? {
        audioDevices().first { $0.uniqueID == uniqueID }
    }

    private static func audioDevices() -> [AVCaptureDevice] {
        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        )
        return discoverySession.devices
    }
}
