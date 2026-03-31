import Foundation

enum DictationPhase: String {
    case idle
    case recording
    case transcribing
    case refining
    case inserting

    var displayName: String {
        switch self {
        case .idle:
            return "Bereit"
        case .recording:
            return "Nimmt auf"
        case .transcribing:
            return "Transkribiert"
        case .refining:
            return "Optimiert Text"
        case .inserting:
            return "Fuegt Text ein"
        }
    }
}
