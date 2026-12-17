import AppKit
import SwiftUI

struct SettingsView: View {
    let settings: SettingsStore
    let loginError: String?
    let revision: Int
    @ObservedObject var heartbeat: HeartbeatState

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            header

            settingsCard("Menu bar") {
                settingRow("Display") {
                    GlassPicker(
                        options: MenuBarDisplay.allCases.map {
                            SegmentOption(value: $0, title: $0.title)
                        },
                        selection: settings.menuBarDisplay,
                        onSelect: { settings.menuBarDisplay = $0 }
                    )
                }

                rowDivider

                settingRow("Temperature") {
                    GlassPicker(
                        options: TempUnit.allCases.map {
                            SegmentOption(value: $0, title: $0.title)
                        },
                        selection: settings.tempUnit,
                        onSelect: { settings.tempUnit = $0 }
                    )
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
                    GlassPicker(
                        options: [
                            SegmentOption(value: 1.0, title: "1 second"),
                            SegmentOption(value: 2.0, title: "2 seconds"),
                            SegmentOption(value: 5.0, title: "5 seconds")
                        ],
                        selection: settings.refreshInterval,
                        onSelect: { settings.refreshInterval = $0 }
                    )
                }

                rowDivider

                toggleRow(
                    "Launch at login",
                    isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.launchAtLogin = $0 }
                    ),
                    warning: loginError
                )
            }

        }
        .padding(16)
        .frame(width: Theme.settingsWidth, height: Theme.settingsHeight)
        .background(AppBackdrop())
    }

    private var header: some View {
        HStack(spacing: 9) {
            HeartbeatIcon(size: 32, active: heartbeat.isActive)

            Text("Vitals")
                .font(.system(size: 16, weight: .semibold))

            Spacer()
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
            .padding(.vertical, 4)
            .glassSurface(cornerRadius: Theme.tileRadius, transparent: true)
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
        .frame(height: 30)
    }

    private func toggleRow(
        _ title: String,
        isOn: Binding<Bool>,
        warning: String? = nil
    ) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 5) {
                Text(title)
                if let warning {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Color(nsColor: .systemOrange))
                        .help(warning)
                }
            }
        }
        .toggleStyle(.checkbox)
        .font(.system(size: 11.5, weight: .medium))
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 26)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Theme.divider)
            .frame(height: 0.5)
    }
}
