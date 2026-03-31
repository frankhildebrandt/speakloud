import AppKit
import ApplicationServices
import Foundation

enum TextInsertionError: LocalizedError {
    case accessibilityPermissionRequired
    case failedToCreateEvents

    var errorDescription: String? {
        switch self {
        case .accessibilityPermissionRequired:
            return "Zum Einfuegen von Text braucht SpeakLoud Zugriff auf Bedienungshilfen."
        case .failedToCreateEvents:
            return "Die Tastatur-Ereignisse fuer das Einfuegen konnten nicht erzeugt werden."
        }
    }
}

enum TextInsertionService {
    private static let pasteKeyCode: CGKeyCode = 9

    static func insert(_ text: String) throws {
        guard AXIsProcessTrusted() else {
            throw TextInsertionError.accessibilityPermissionRequired
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: pasteKeyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: pasteKeyCode, keyDown: false) else {
            throw TextInsertionError.failedToCreateEvents
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
