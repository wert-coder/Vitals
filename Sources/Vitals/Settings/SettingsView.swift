import AppKit
import SwiftUI

struct SettingsView: View {
    let settings: SettingsStore
    let loginError: String?
    let revision: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            settingsCard("Menu bar", tint: Theme.cpu) {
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

            settingsCard("System", tint: Theme.memory) {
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
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .frame(width: 420, height: 350)
        .background(AmbientBackdrop())
    }

    private var header: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.cpu, Theme.memory],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6)
                    }
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 1) {
                Text("Vitals")
                    .font(.system(size: 17, weight: .semibold))
                Text("Menu bar system monitor")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("1.0")
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background {
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.5)
                        }
                }
        }
    }

    private func settingsCard<Content: View>(
        _ title: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.7)
                .foregroundStyle(.tertiary)

            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.16), Color.clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [tint.opacity(0.07), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.45),
                                        Color.white.opacity(0.10),
                                        Color.primary.opacity(0.05)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.7
                            )
                    }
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
        Divider().opacity(0.55)
    }
}
