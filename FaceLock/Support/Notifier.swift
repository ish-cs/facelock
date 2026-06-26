import UserNotifications
import os

/// Local notifications when FaceLock locks the screen.
enum Notifier {
    private static let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "notifier")

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error { logger.error("notification auth failed: \(error.localizedDescription)") }
            else { logger.info("notification auth granted=\(granted)") }
        }
    }

    static func lockFired(reason: String) {
        let content = UNMutableNotificationContent()
        content.title = "FaceLock"
        content.body = "Screen locked — \(reason)"
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
