import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var settings: AppSettings
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        Form {
            Section("Lock rules") {
                Toggle("Lock when a stranger appears and I'm away (Strict)",
                       isOn: $settings.strictEnabled)
                Toggle("Lock whenever a stranger appears (even if I'm here)",
                       isOn: $settings.strangerAlwaysEnabled)
                Toggle("Lock after I walk away (empty room)",
                       isOn: $settings.walkAwayEnabled)
            }

            Section("Timing") {
                VStack(alignment: .leading) {
                    Text("Grace period: \(settings.graceSeconds, specifier: "%.0f")s")
                    Slider(value: $settings.graceSeconds, in: 0...10, step: 1)
                    Text("How long the condition must hold before locking.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if settings.walkAwayEnabled {
                    VStack(alignment: .leading) {
                        Text("Walk-away delay: \(settings.walkAwaySeconds, specifier: "%.0f")s")
                        Slider(value: $settings.walkAwaySeconds, in: 5...120, step: 5)
                    }
                }
            }

            Section("Recognition") {
                VStack(alignment: .leading) {
                    Text("Match sensitivity")
                    Slider(value: $settings.sensitivity, in: 0...1)
                    Text("Higher = stricter (more likely to treat a face as a stranger). Watch the live distance in the menu while tuning.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("General") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in LoginItem.setEnabled(on) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .onChange(of: settings.strictEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.strangerAlwaysEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.walkAwayEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.graceSeconds) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.walkAwaySeconds) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.sensitivity) { _, _ in app.applySettingsChange() }
    }
}
