import SwiftUI

struct MoreView: View {
    private var versionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(L10n.t("settings")) { SettingsView(embedded: true) }
                    NavigationLink(L10n.t("help")) { HelpView() }
                    if AppPrefs.shared.paywallEnabled {
                        NavigationLink(L10n.t("paywall")) { PaywallView() }
                    }
                }
                Section(L10n.t("about")) {
                    LabeledContent(L10n.t("version"), value: versionText)
                    Text("Android ile aynı gün dosyası formatı (JSON/GPX). Harita ve sekmeler iOS’ta MapKit ile sunulur.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle(L10n.t("tab_more"))
        }
    }
}
