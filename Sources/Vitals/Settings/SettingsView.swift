import AppKit
import SwiftUI

struct SettingsView: View {
    let settings: SettingsStore
    let loginError: String?
    let revision: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.cpu, Theme.memory],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Vitals")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Menu bar system monitor")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 14) {
                settingRow("Menu bar") {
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
                    .frame(width: 210)
                }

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
                    .frame(width: 210)
                }

                settingRow("Refresh") {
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
                    .frame(width: 210)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Toggle(
                    "Show GPU utilization",
                    isOn: Binding(
                        get: { settings.showGPU },
                        set: { settings.showGPU = $0 }
                    )
                )
                Toggle(
                    "Launch at login",
                    isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.launchAtLogin = $0 }
                    )
                )

                if let loginError {
                    Text(loginError)
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)

            HStack {
                Text("Vitals 1.0")
                Spacer()
                Text("CPU · Memory · Sensors · Network")
            }
            .font(.system(size: 9))
            .foregroundStyle(.tertiary)
        }
        .padding(20)
        .frame(width: 420, height: 350)
    }

    private func settingRow<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .medium))
            Spacer()
            content()
        }
    }
}
