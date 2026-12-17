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
        .background(AppBackdrop())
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
                .glassSurface(cornerRadius: 999)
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
