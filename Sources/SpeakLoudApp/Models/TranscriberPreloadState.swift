import Foundation

enum TranscriberPreloadState: Equatable, Sendable {
    case idle
    case loading
    case ready
    case failed(String)

    var displayName: String {
        switch self {
        case .idle:
            return "Modell noch nicht geladen"
        case .loading:
            return "Modell wird vorgeladen"
        case .ready:
            return "Modell bereit"
        case .failed:
            return "Modell konnte nicht geladen werden"
        }
    }

    var detailText: String {
        switch self {
        case .idle:
            return "Das ausgewaehlte Transkriptionsmodell wird beim App-Start im Hintergrund vorbereitet."
        case .loading:
            return "Das ausgewaehlte Transkriptionsmodell wird im Hintergrund geladen. Beim ersten Start kann ein Download noetig sein."
        case .ready:
            return "Das ausgewaehlte Transkriptionsmodell ist geladen und bereit fuer das naechste Diktat."
        case .failed(let message):
            return message
        }
    }
}
