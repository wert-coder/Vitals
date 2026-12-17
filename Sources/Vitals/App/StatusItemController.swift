import AppKit
import Combine

final class StatusItemController: NSObject {
    private let statusItem: NSStatusItem
    private let statusView = StatusBarView(frame: .zero)
    private let store: MetricsStore
    private let settings: SettingsStore
    private var cancellables = Set<AnyCancellable>()

    var onTogglePopover: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    var button: NSStatusBarButton? {
        statusItem.button
    }

    init(store: MetricsStore, settings: SettingsStore) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: 52)
        self.store = store
        self.settings = settings
        super.init()

        configureButton()
        observe()
        updateLabel()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }

        /* The heartbeat and the readout are drawn by one custom subview so the
           ECG can animate independently of the text updates. */
        button.image = nil
        button.title = ""
        button.imagePosition = .noImage
        statusView.frame = button.bounds
        statusView.autoresizingMask = [.width, .height]
        button.addSubview(statusView)

        button.target = self
        button.action = #selector(handleClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "Vitals — system monitor"
    }

    private static let iconOnlyWidth = StatusBarView.width(for: nil)
    private static let cpuOnlyWidth = StatusBarView.width(for: "100%")
    private static let cpuAndTempWidth = StatusBarView.width(for: "100% · 105°")

    private func observe() {
        store.$state
            .sink { [weak self] _ in
                self?.updateLabel()
            }
            .store(in: &cancellables)

        settings.$menuBarDisplay
            .sink { [weak self] _ in
                self?.updateLabel()
            }
            .store(in: &cancellables)

        settings.$tempUnit
            .sink { [weak self] _ in
                self?.updateLabel()
            }
            .store(in: &cancellables)
    }

    private func updateLabel() {
        guard let button = statusItem.button else { return }

        let snapshot = store.state.snapshot
        let cpu = Int((snapshot.cpu.total * 100).rounded())
        let temperature = snapshot.thermal.cpuTemp.map {
            Int(settings.tempUnit.convert($0).rounded())
        }

        switch settings.menuBarDisplay {
        case .iconOnly:
            statusItem.length = Self.iconOnlyWidth
            statusView.setLabel("", showsLabel: false)
            button.setAccessibilityLabel("Vitals")

        case .iconCPU:
            statusItem.length = Self.cpuOnlyWidth
            statusView.setLabel("\(cpu)%", showsLabel: true)
            button.setAccessibilityLabel("Vitals, CPU \(cpu) percent")

        case .iconCPUAndTemp:
            statusItem.length = Self.cpuAndTempWidth
            if let temperature {
                statusView.setLabel("\(cpu)% · \(temperature)°", showsLabel: true)
                button.setAccessibilityLabel("Vitals, CPU \(cpu) percent, \(temperature) degrees")
            } else {
                statusView.setLabel("\(cpu)%", showsLabel: true)
                button.setAccessibilityLabel("Vitals, CPU \(cpu) percent")
            }
        }

        if statusView.frame.size != button.bounds.size {
            statusView.frame = button.bounds
        }
    }

    @objc private func handleClick() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            onTogglePopover?()
        }
    }

    private func showMenu() {
        guard let button = statusItem.button, let event = NSApp.currentEvent else {
            return
        }
        NSMenu.popUpContextMenu(makeMenu(), with: event, for: button)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        let open = NSMenuItem(title: "Open Vitals", action: #selector(openVitals), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let about = NSMenuItem(title: "About Vitals", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        menu.addItem(.separator())

        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.tag = 100
        login.state = settings.launchAtLogin ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Vitals", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    @objc private func openVitals() {
        onTogglePopover?()
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func toggleLogin() {
        settings.launchAtLogin.toggle()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

extension StatusItemController: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        if let item = menu.items.first(where: { $0.tag == 100 }) {
            item.state = settings.launchAtLogin ? .on : .off
        }
    }
}
