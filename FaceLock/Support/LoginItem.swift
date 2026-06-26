import ServiceManagement
import os

/// Launch-at-login via the modern SMAppService API (macOS 13+).
enum LoginItem {
    private static let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "loginitem")

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            logger.error("login item toggle failed: \(error.localizedDescription)")
        }
    }
}
