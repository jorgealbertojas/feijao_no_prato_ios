// NotificationManager.swift
// iOS equivalent of ReengagementScheduler + ReengagementNotificationWorker (Android)
// Schedules local re-engagement notifications at 2, 5, 7, 10 and 30 days of inactivity.

import UserNotifications

enum NotificationManager {

    // Android: notificationDays = listOf(2, 5, 7, 10, 30)
    private static let scheduleDays = [2, 5, 7, 10, 30]

    // MARK: - Permission

    static func requestAuthorization(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    static func checkAuthorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async { completion(settings.authorizationStatus) }
        }
    }

    // MARK: - Schedule

    /// Cancel existing re-engagement notifications and schedule new ones from now.
    /// Called every time the user opens the app — mirrors UserEngagementManager.onUserOpenedApp().
    static func reschedule() {
        cancelAll {
            scheduleAll()
        }
    }

    private static func cancelAll(completion: @escaping () -> Void) {
        let identifiers = scheduleDays.map { notificationId(for: $0) }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        completion()
    }

    private static func scheduleAll() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else { return }
            scheduleDays.forEach { schedule(days: $0) }
        }
    }

    private static func schedule(days: Int) {
        let content = UNMutableNotificationContent()
        content.title = title(for: days)
        content.body = message(for: days)
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(days * 24 * 60 * 60),
            repeats: false
        )

        let request = UNNotificationRequest(
            identifier: notificationId(for: days),
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private static func notificationId(for days: Int) -> String {
        "reengagement_notification_\(days)"
    }

    // MARK: - Content — mirrors ReengagementNotificationWorker.showNotification()

    private static func title(for days: Int) -> String {
        switch days {
        case 2:  return "Sentimos sua falta!"
        case 5:  return "O Feijuca te espera!"
        case 7:  return "Volta, vai!!!"
        case 10: return "O Feijuca está com saudades"
        case 30: return "Que tal recomeçar?"
        default: return "Volte para o app e continue sua jornada."
        }
    }

    private static func message(for days: Int) -> String {
        switch days {
        case 2:  return "Vamos aprender mais no app?"
        case 5:  return "Continue sua jornada e acumule mais feijões!"
        case 7:  return "Venha explorar os conteúdos do Feijão no Prato!"
        case 10: return "Siga construindo sua jornada de autocuidado!"
        case 30: return "Volte quando quiser. Tem muito para descobrir!"
        default: return "Volte para o app e continue sua jornada."
        }
    }
}
