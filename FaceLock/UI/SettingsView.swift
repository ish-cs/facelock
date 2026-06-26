import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var settings: AppSettings
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.l) {
                HStack(spacing: Tokens.m) {
                    IconTile(systemName: "gearshape.fill", size: 32)
                    Text("FaceLock Settings").font(.title2.weight(.semibold))
                    Spacer()
                }

                section("Lock rules") {
                    toggle("Lock when a stranger appears and I'm away (Strict)", $settings.strictEnabled)
                    rowDivider
                    toggle("Lock whenever a stranger appears (even if I'm here)", $settings.strangerAlwaysEnabled)
                    rowDivider
                    toggle("Lock after I walk away (empty room)", $settings.walkAwayEnabled)
                }

                section("Timing") {
                    slider(title: "Grace period", value: $settings.graceSeconds, range: 0...10, step: 1,
                           caption: "How long the condition must hold before locking.")
                    if settings.walkAwayEnabled {
                        rowDivider
                        slider(title: "Walk-away delay", value: $settings.walkAwaySeconds, range: 5...120, step: 5,
                               caption: "Delay after you leave before locking.")
                    }
                }

                section("Recognition") {
                    VStack(alignment: .leading, spacing: Tokens.s) {
                        HStack {
                            Text("Match sensitivity")
                            Spacer()
                            Text(String(format: "thr %.2f", settings.matchThreshold))
                                .foregroundStyle(.secondary).monospacedDigit()
                        }
                        Slider(value: $settings.sensitivity, in: 0...1).tint(.blue)
                        Text("Higher = stricter (more likely to treat a face as a stranger). Watch the live distance in the menu while tuning.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                section("Security & alerts") {
                    toggle("Liveness check (anti-spoof) — a photo of you won't pass", $settings.livenessEnabled)
                    rowDivider
                    toggle("Notify me when the screen locks", $settings.notificationsEnabled)
                }

                section("General") {
                    Toggle("Launch at login", isOn: $launchAtLogin)
                        .toggleStyle(.switch).tint(.blue)
                        .onChange(of: launchAtLogin) { _, on in LoginItem.setEnabled(on) }
                    rowDivider
                    HStack {
                        Spacer()
                        Button("Reset to Defaults") { resetDefaults() }
                            .buttonStyle(.glass)
                    }
                }
            }
            .padding(Tokens.xl)
        }
        .frame(width: 460, height: 600)
        .onChange(of: settings.strictEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.strangerAlwaysEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.walkAwayEnabled) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.graceSeconds) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.walkAwaySeconds) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.sensitivity) { _, _ in app.applySettingsChange() }
        .onChange(of: settings.livenessEnabled) { _, _ in app.applySettingsChange() }
    }

    // MARK: building blocks

    @ViewBuilder
    private func section<C: View>(_ title: String, @ViewBuilder _ content: @escaping () -> C) -> some View {
        VStack(alignment: .leading, spacing: Tokens.s) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            GlassCard(padding: Tokens.m) {
                VStack(alignment: .leading, spacing: Tokens.m) { content() }
            }
        }
    }

    private func toggle(_ label: String, _ binding: Binding<Bool>) -> some View {
        Toggle(label, isOn: binding).toggleStyle(.switch).tint(.blue)
    }

    private func slider(title: String, value: Binding<Double>, range: ClosedRange<Double>,
                        step: Double, caption: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.xs) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.wrappedValue))s").foregroundStyle(.secondary).monospacedDigit()
            }
            Slider(value: value, in: range, step: step).tint(.blue)
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var rowDivider: some View { Divider().opacity(0.15) }

    private func resetDefaults() {
        let d = PolicyConfig.default
        settings.strictEnabled = d.strictEnabled
        settings.strangerAlwaysEnabled = d.strangerAlwaysEnabled
        settings.walkAwayEnabled = d.walkAwayEnabled
        settings.graceSeconds = d.graceSeconds
        settings.walkAwaySeconds = d.walkAwaySeconds
        settings.sensitivity = 0.5
        app.applySettingsChange()
    }
}
