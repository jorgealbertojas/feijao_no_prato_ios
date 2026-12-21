// UserEngagementManager.swift
// iOS equivalent of UserEngagementManager.kt (Android)
// Call onUserOpenedApp() every time the app becomes active.

import Foundation

enum UserEngagementManager {

    static func onUserOpenedApp() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "last_open_time")
        NotificationManager.reschedule()
    }
}
