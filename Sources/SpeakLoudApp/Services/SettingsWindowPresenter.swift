import AppKit
import SwiftUI

@MainActor
final class SettingsWindowPresenter: ObservableObject {
    private let settingsStore: SettingsStore
    private let permissionsManager: PermissionsManager
    private let audioDeviceManager: AudioDeviceManager
    private let coordinator: InPlaceDictationCoordinator
    private var window: NSWindow?
    private var windowDelegate: WindowDelegate?

    init(
        settingsStore: SettingsStore,
        permissionsManager: PermissionsManager,
        audioDeviceManager: AudioDeviceManager,
        coordinator: InPlaceDictationCoordinator
    ) {
        self.settingsStore = settingsStore
        self.permissionsManager = permissionsManager
        self.audioDeviceManager = audioDeviceManager
        self.coordinator = coordinator
    }

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }

        let view = SettingsView()
            .environmentObject(settingsStore)
            .environmentObject(permissionsManager)
            .environmentObject(audioDeviceManager)
            .environmentObject(coordinator)

        let hostingController = NSHostingController(rootView: view)
        let settingsWindow = NSWindow(contentViewController: hostingController)
        settingsWindow.title = "Settings"
        settingsWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        settingsWindow.setContentSize(NSSize(width: 820, height: 560))
        settingsWindow.center()
        settingsWindow.isReleasedWhenClosed = false
        let delegate = WindowDelegate { [weak self] in
            self?.window = nil
            self?.windowDelegate = nil
        }
        settingsWindow.delegate = delegate

        window = settingsWindow
        windowDelegate = delegate
        settingsWindow.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}

private final class WindowDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
