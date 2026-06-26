import SwiftUI

@main
struct FaceLockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(delegate.app)
                .environmentObject(delegate.settings)
        } label: {
            MenuBarLabel()
                .environmentObject(delegate.app)
        }
        .menuBarExtraStyle(.window)

        Window("Enroll Your Face", id: "enroll") {
            EnrollmentView()
                .environmentObject(delegate.app)
        }
        .windowResizability(.contentSize)

        Window("Intruder Log", id: "intruders") {
            IntruderView()
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .environmentObject(delegate.app)
                .environmentObject(delegate.settings)
        }
    }
}

/// Holds the long-lived app objects and kicks off monitoring at launch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings: AppSettings
    let app: AppState

    override init() {
        let s = AppSettings()
        self.settings = s
        self.app = AppState(settings: s)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        app.bootstrap()
    }
}
