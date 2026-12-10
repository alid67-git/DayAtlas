import SwiftUI

@main
struct DayAtlasApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var billing = SubscriptionManager.shared

    init() {
        AppLocale.applyFromPrefs()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if AppPrefs.shared.paywallEnabled && !billing.entitled {
                    PaywallView()
                } else {
                    RootTabView()
                }
            }
            .task {
                billing.start()
                FolderBackup.maybeRunDaily()
            }
        }
    }
}
