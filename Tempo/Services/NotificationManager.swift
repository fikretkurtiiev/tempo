import Foundation
import UserNotifications

@Observable
@MainActor
final class NotificationManager {
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let breakNotificationId = "tempo.break"

    func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
            authorizationStatus = granted ? .authorized : .denied
        } catch {
            authorizationStatus = .denied
        }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func scheduleBreakNotification(intervalSeconds: TimeInterval) {
        guard authorizationStatus == .authorized else { return }
        cancelBreakNotification()

        let content = UNMutableNotificationContent()
        content.title = "Take a coffee break ☕️"
        content.body = "You've been tracking for a while. Step away for a bit."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(60, intervalSeconds),
            repeats: true
        )

        let request = UNNotificationRequest(
            identifier: breakNotificationId,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request)
    }

    func cancelBreakNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [breakNotificationId])
    }
}
