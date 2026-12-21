// FeijaoNoPratoApp.swift

import SwiftUI

@main
struct FeijaoNoPratoApp: App {

    @StateObject private var appDependencies = AppDependencies()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDependencies)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                UserEngagementManager.onUserOpenedApp()
            }
        }
    }

}
