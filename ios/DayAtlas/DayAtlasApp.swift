import SwiftUI

@main
struct DayAtlasApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var billing = SubscriptionManager.shared
    @State private var paywallDismissed = false

    init() {
        AppLocale.applyFromPrefs()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if AppPrefs.shared.paywallEnabled && !billing.entitled && !paywallDismissed {
                    PaywallView {
                        // Closing the lock returns to the diary. The toggle in
                        // Settings can turn the paywall on again.
                        AppPrefs.shared.paywallEnabled = false
                        paywallDismissed = true
                    }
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
