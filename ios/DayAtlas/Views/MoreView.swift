import SwiftUI

struct MoreView: View {
    @State private var showSettings = false

    private var versionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink("Ayarlar") { SettingsView(embedded: true) }
                    NavigationLink("Yardım") { HelpView() }
                }
                Section("Hakkında") {
                    LabeledContent("Sürüm", value: versionText)
                    Text("Android ile aynı gün dosyası formatı (JSON/GPX). Harita ve sekmeler iOS’ta MapKit ile sunulur.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Diğer")
        }
    }
}
