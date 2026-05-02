import AppKit
import SwiftUI

@MainActor
final class RecordingHUDWindowPresenter: ObservableObject {
    private let coordinator: InPlaceDictationCoordinator
    private var panel: NSPanel?
    private var panelDelegate: RecordingHUDPanelDelegate?

    init(coordinator: InPlaceDictationCoordinator) {
        self.coordinator = coordinator
    }

    func show() {
        if let panel {
            position(panel)
            panel.orderFrontRegardless()
            return
        }

        let view = RecordingHUDView()
            .environmentObject(coordinator)

        let hostingController = NSHostingController(rootView: view)
        let hudPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 600),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        hudPanel.contentViewController = hostingController
        hudPanel.isOpaque = false
        hudPanel.backgroundColor = .clear
        hudPanel.hasShadow = false
        hudPanel.hidesOnDeactivate = false
        hudPanel.isMovableByWindowBackground = true
        hudPanel.isReleasedWhenClosed = false
        hudPanel.level = .floating
        hudPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hudPanel.becomesKeyOnlyIfNeeded = true

        let delegate = RecordingHUDPanelDelegate { [weak self] in
            self?.panel = nil
            self?.panelDelegate = nil
        }
        hudPanel.delegate = delegate

        panel = hudPanel
        panelDelegate = delegate
        position(hudPanel)
        hudPanel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func position(_ panel: NSPanel) {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else {
            panel.center()
            return
        }

        let panelSize = panel.frame.size
        let origin = NSPoint(
            x: visibleFrame.midX - panelSize.width / 2,
            y: visibleFrame.midY - panelSize.height / 2
        )
        panel.setFrameOrigin(origin)
    }
}

private final class RecordingHUDPanelDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
