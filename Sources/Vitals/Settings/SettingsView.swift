import AppKit
import SwiftUI

struct SettingsView: View {
    let settings: SettingsStore
    let loginError: String?
    let revision: Int
    @ObservedObject var heartbeat: HeartbeatState

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            header

            settingsCard("Menu bar") {
                settingRow("Display") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { settings.menuBarDisplay },
                            set: { settings.menuBarDisplay = $0 }
                        )
                    ) {
                        ForEach(MenuBarDisplay.allCases) { display in
                            Text(display.title).tag(display)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 196)
                }

                rowDivider

                settingRow("Temperature") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { settings.tempUnit },
                            set: { settings.tempUnit = $0 }
                        )
                    ) {
                        ForEach(TempUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 196)
                }

                rowDivider

                toggleRow(
                    "Show GPU utilization",
                    isOn: Binding(
                        get: { settings.showGPU },
                        set: { settings.showGPU = $0 }
                    )
                )
            }

            settingsCard("System") {
                settingRow("Refresh rate") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { settings.refreshInterval },
                            set: { settings.refreshInterval = $0 }
                        )
                    ) {
                        Text("1 second").tag(1.0)
                        Text("2 seconds").tag(2.0)
                        Text("5 seconds").tag(5.0)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 196)
                }

                rowDivider

                toggleRow(
                    "Launch at login",
                    isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.launchAtLogin = $0 }
                    )
                )

                if let loginError {
                    Text(loginError)
                        .font(.system(size: 10))
                        .foregroundStyle(Color(nsColor: .systemRed))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 4)
                }
            }

            Spacer(minLength: 0)

            Text("Local only · No analytics")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .frame(width: 420, height: 356)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 11) {
            HeartbeatIcon(size: 38, active: heartbeat.isActive)

            VStack(alignment: .leading, spacing: 1) {
                Text("Vitals")
                    .font(.system(size: 17, weight: .semibold))
                Text("Menu bar system monitor")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("1.0")
                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background {
                    Capsule(style: .continuous)
                        .fill(Theme.card)
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Theme.cardBorder, lineWidth: 0.5)
                        }
                }
        }
    }

    private func settingsCard<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(0.7)
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.card)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 0.7)
            }
        }
    }

    private func settingRow<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
            Spacer(minLength: 8)
            content()
        }
        .frame(height: 32)
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .toggleStyle(.checkbox)
            .font(.system(size: 11.5, weight: .medium))
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 28)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Theme.divider)
            .frame(height: 0.5)
    }
}
