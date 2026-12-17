import Combine
import Foundation
import ServiceManagement

final class SettingsStore: ObservableObject {
    private enum Keys {
        static let refreshInterval = "refreshInterval"
        static let menuBarDisplay = "menuBarDisplay"
        static let tempUnit = "tempUnit"
        static let showGPU = "showGPU"
        static let networkScope = "networkScope"
    }

    private let defaults = UserDefaults.standard
    private var isSyncingLoginItem = false

    @Published var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Keys.refreshInterval) }
    }

    @Published var menuBarDisplay: MenuBarDisplay {
        didSet { defaults.set(menuBarDisplay.rawValue, forKey: Keys.menuBarDisplay) }
    }

    @Published var tempUnit: TempUnit {
        didSet { defaults.set(tempUnit.rawValue, forKey: Keys.tempUnit) }
    }

    @Published var showGPU: Bool {
        didSet { defaults.set(showGPU, forKey: Keys.showGPU) }
    }

    @Published var networkScope: NetworkScope {
        didSet { defaults.set(networkScope.rawValue, forKey: Keys.networkScope) }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            guard !isSyncingLoginItem else { return }
            updateLoginItem()
        }
    }

    @Published var loginItemError: String?

    init() {
        let storedInterval = defaults.double(forKey: Keys.refreshInterval)
        refreshInterval = storedInterval > 0 ? storedInterval : 1.0
        menuBarDisplay = MenuBarDisplay(rawValue: defaults.string(forKey: Keys.menuBarDisplay) ?? "") ?? .iconCPUAndTemp
        tempUnit = TempUnit(rawValue: defaults.string(forKey: Keys.tempUnit) ?? "") ?? .celsius
        showGPU = defaults.object(forKey: Keys.showGPU) as? Bool ?? true
        networkScope = NetworkScope(rawValue: defaults.string(forKey: Keys.networkScope) ?? "") ?? .live
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func updateLoginItem() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }

            if SMAppService.mainApp.status == .requiresApproval {
                loginItemError = "Approve Vitals in System Settings › General › Login Items."
            } else {
                loginItemError = nil
            }
        } catch {
            loginItemError = error.localizedDescription
            isSyncingLoginItem = true
            launchAtLogin = SMAppService.mainApp.status == .enabled
            isSyncingLoginItem = false
        }
    }
}
