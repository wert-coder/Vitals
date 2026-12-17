import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private lazy var engine = MetricsEngine(settings: settings)

    private var statusController: StatusItemController!
    private var popoverController: PopoverController!
    private var settingsWindowController: SettingsWindowController?
    private var instanceObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusController = StatusItemController(store: engine.store, settings: settings)
        popoverController = PopoverController(
            store: engine.store,
            settings: settings,
            onSettings: { [weak self] in
                self?.openSettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        statusController.onTogglePopover = { [weak self] in
            guard let self else { return }
            self.popoverController.toggle(relativeTo: self.statusController.button)
        }
        statusController.onOpenSettings = { [weak self] in
            self?.openSettings()
        }

        instanceObserver = DistributedNotificationCenter.default().addObserver(
            forName: SingleInstance.activateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            NSApp.activate()
            self.popoverController.show(relativeTo: self.statusController.button)
        }

        engine.start()

        if CommandLine.arguments.contains("--open-popover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self else { return }
                self.popoverController.toggle(relativeTo: self.statusController.button)
            }
        }

        if CommandLine.arguments.contains("--open-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.openSettings()
            }
        }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceCenter.addObserver(
            self,
            selector: #selector(systemWillSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        workspaceCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        workspaceCenter.addObserver(
            self,
            selector: #selector(systemWillSleep),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        workspaceCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let instanceObserver {
            DistributedNotificationCenter.default().removeObserver(instanceObserver)
        }
        engine.stop()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    @objc private func systemWillSleep() {
        engine.pause()
    }

    @objc private func systemDidWake() {
        engine.resume()
    }

    private func openSettings() {
        popoverController.close()

        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(settings: settings)
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
    }
}
