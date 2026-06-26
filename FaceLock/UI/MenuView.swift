import SwiftUI
import AppKit

/// The menu-bar status icon, kept reactive by observing AppState.
struct MenuBarLabel: View {
    @EnvironmentObject var app: AppState
    var body: some View { Image(systemName: app.iconName) }
}

/// The Liquid Glass window shown when the menu-bar icon is clicked.
struct MenuView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        GlassEffectContainer(spacing: Tokens.s) {
            VStack(alignment: .leading, spacing: Tokens.m) {
                header

                if !app.cameraAuthorized {
                    notAuthorized
                } else {
                    statusCard
                    if app.isEnrolled {
                        MenuActionRow(systemName: app.isPaused ? "play.fill" : "pause.fill",
                                      title: app.isPaused ? "Resume Monitoring" : "Pause Monitoring",
                                      subtitle: app.isPaused ? "Start watching again" : "Temporarily stop monitoring") {
                            app.isPaused ? app.resume() : app.pause()
                        }
                        MenuActionRow(systemName: "faceid", title: "Re-enroll Face",
                                      subtitle: "Update your face data") { openEnroll() }
                    } else {
                        MenuActionRow(systemName: "faceid", title: "Enroll Your Face",
                                      subtitle: "Teach FaceLock your face") { openEnroll() }
                    }
                }

                Divider().opacity(0.25)
                intruderRow
                settingsRow
                MenuActionRow(systemName: "power", title: "Quit FaceLock",
                              subtitle: "Stop and quit the app", tint: .secondary) {
                    NSApplication.shared.terminate(nil)
                }
            }
            .padding(Tokens.l)
            .frame(width: 300)
        }
    }

    private var header: some View {
        HStack(spacing: Tokens.m) {
            IconTile(systemName: "eye", size: 44)
            Text("FaceLock").font(.title2.weight(.semibold))
            Spacer()
        }
    }

    private var statusCard: some View {
        GlassCard {
            HStack(spacing: Tokens.m) {
                IconTile(systemName: statusIcon, tint: statusTint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.statusText).font(.body.weight(.medium))
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var notAuthorized: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: Tokens.s) {
                Text("Camera access is required to watch for strangers.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Grant Camera Access") { app.requestCameraAccess() }
                    .buttonStyle(.glassProminent)
            }
        }
    }

    private var intruderRow: some View {
        MenuActionRow(systemName: "person.fill.viewfinder",
                      title: "Intruder Log",
                      subtitle: app.intruderCount == 0 ? "No events recorded" : "\(app.intruderCount) recorded",
                      tint: .orange) {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "intruders")
        }
    }

    private var settingsRow: some View {
        SettingsLink {
            RowLabel(systemName: "gearshape.fill", title: "Settings…",
                     subtitle: "Configure FaceLock", tint: .secondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // Pin icon when the owner is present, matching the mockup; else state icon.
    private var statusIcon: String {
        app.statusText == "You're here" ? "location.fill" : app.iconName
    }

    private var statusTint: Color {
        switch app.iconName {
        case "exclamationmark.shield", "lock.fill", "exclamationmark.triangle": return .orange
        case "pause.circle": return .secondary
        default: return .blue
        }
    }

    private var detail: String {
        var parts = ["\(app.lastFaceCount) face\(app.lastFaceCount == 1 ? "" : "s")"]
        if let d = app.lastMinDistance { parts.append(String(format: "dist %.2f", d)) }
        if app.isEnrolled { parts.append(String(format: "thr %.2f", settings.matchThreshold)) }
        return parts.joined(separator: " · ")
    }

    private func openEnroll() {
        NSApp.activate(ignoringOtherApps: true)
        app.startEnrollment()
        openWindow(id: "enroll")
    }
}
