import SwiftUI
import AppKit

/// The menu-bar status icon, kept reactive by observing AppState.
struct MenuBarLabel: View {
    @EnvironmentObject var app: AppState
    var body: some View { Image(systemName: app.iconName) }
}

/// The window shown when the menu-bar icon is clicked.
struct MenuView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: app.iconName)
                Text("FaceLock").font(.headline)
                Spacer()
            }
            Divider()

            if !app.cameraAuthorized {
                Text("Camera access is required to watch for strangers.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Grant Camera Access") { app.requestCameraAccess() }
            } else {
                Label(app.statusText, systemImage: app.iconName)
                    .font(.callout)
                Text(detail)
                    .font(.caption).foregroundStyle(.secondary)

                if app.isEnrolled {
                    if app.isPaused {
                        Button("Resume Monitoring") { app.resume() }
                    } else {
                        Button("Pause Monitoring") { app.pause() }
                    }
                    Button("Re-enroll Face") { openEnroll() }
                } else {
                    Button("Enroll Your Face") { openEnroll() }
                }
            }

            Divider()
            SettingsLink { Text("Settings…") }
            Button("Quit FaceLock") { NSApplication.shared.terminate(nil) }
        }
        .padding(12)
        .frame(width: 264)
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
