import AppKit
import Combine
import SwiftUI

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let settings: SettingsStore
    private let hosting: NSHostingController<SettingsView>
    private var revision = 0
    private var cancellables = Set<AnyCancellable>()

    init(settings: SettingsStore) {
        self.settings = settings
        self.hosting = NSHostingController(
            rootView: SettingsView(
                settings: settings,
                loginError: settings.loginItemError,
                revision: 0
            )
        )

        let window = NSWindow(contentViewController: hosting)
        window.title = "Vitals Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("VitalsSettingsWindow")

        super.init(window: window)
        window.delegate = self

        settings.objectWillChange
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refresh()
                }
            }
            .store(in: &cancellables)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func refresh() {
        revision += 1
        hosting.rootView = SettingsView(
            settings: settings,
            loginError: settings.loginItemError,
            revision: revision
        )
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
