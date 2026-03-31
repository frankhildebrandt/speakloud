import HotKey
import Foundation

final class HotkeyService {
    private var hotKey: HotKey?

    func registerToggle(handler: @escaping @MainActor () -> Void) {
        hotKey = HotKey(key: .d, modifiers: [.command, .shift])
        hotKey?.keyDownHandler = {
            Task { @MainActor in
                handler()
            }
        }
    }
}
