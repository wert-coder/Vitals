import AppKit
import Combine
import SwiftUI

final class PopoverController: NSObject, NSPopoverDelegate {
    private let popover = NSPopover()
    private let store: MetricsStore
    private let settings: SettingsStore
    private let hosting: NSHostingController<PopoverView>
    private let heartbeat = HeartbeatState()
    private let onSettings: () -> Void
    private let onQuit: () -> Void

    private var processMode: ProcessMode = .cpu
    private var revision = 0
    private var closedAt = Date.distantPast
    private var cancellables = Set<AnyCancellable>()

    init(
        store: MetricsStore,
        settings: SettingsStore,
        onSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.store = store
        self.settings = settings
        self.onSettings = onSettings
        self.onQuit = onQuit
        self.hosting = NSHostingController(
            rootView: PopoverView(
                state: store.state,
                settings: settings,
                processMode: .cpu,
                revision: 0,
                heartbeat: heartbeat,
                onProcessModeChange: { _ in },
                onSettings: onSettings,
                onQuit: onQuit
            )
        )

        super.init()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentSize = NSSize(width: Theme.width, height: Theme.height)
        popover.contentViewController = hosting

        store.$state
            .sink { [weak self] _ in
                guard let self, self.popover.isShown else { return }
                self.refresh()
            }
            .store(in: &cancellables)

        settings.objectWillChange
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    guard let self, self.popover.isShown else { return }
                    self.refresh()
                }
            }
            .store(in: &cancellables)

        refresh()
    }

    private func refresh() {
        revision += 1
        hosting.rootView = PopoverView(
            state: store.state,
            settings: settings,
            processMode: processMode,
            revision: revision,
            heartbeat: heartbeat,
            onProcessModeChange: { [weak self] mode in
                guard let self else { return }
                self.processMode = mode
                self.refresh()
            },
            onSettings: onSettings,
            onQuit: onQuit
        )
    }

    func show(relativeTo button: NSStatusBarButton?) {
        guard !popover.isShown else { return }

        /* Clicking the status item while open makes the transient popover close
           first; don't immediately reopen it on the same click. */
        if Date().timeIntervalSince(closedAt) < 0.25 {
            return
        }

        guard let button else { return }
        refresh()
        heartbeat.isActive = false
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()

        /* Let the popover window appear first, then ease the content in. */
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
            guard let self, self.popover.isShown else { return }
            self.heartbeat.isActive = true
        }
    }

    func toggle(relativeTo button: NSStatusBarButton?) {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        show(relativeTo: button)
    }

    func close() {
        if popover.isShown {
            popover.performClose(nil)
        }
    }

    func popoverDidShow(_ notification: Notification) {
        heartbeat.isActive = true
    }

    func popoverDidClose(_ notification: Notification) {
        heartbeat.isActive = false
        closedAt = Date()
    }
}
