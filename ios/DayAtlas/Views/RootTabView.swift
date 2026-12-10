import SwiftUI

/// Android bottom nav: Daily / Stats / Routes / More.
struct RootTabView: View {
    var body: some View {
        TabView {
            DailyView()
                .tabItem { Label(L10n.t("tab_daily"), systemImage: "map") }
            StatsView()
                .tabItem { Label(L10n.t("tab_stats"), systemImage: "chart.bar") }
            RoutesView()
                .tabItem { Label(L10n.t("tab_routes"), systemImage: "figure.walk") }
            MoreView()
                .tabItem { Label(L10n.t("tab_more"), systemImage: "ellipsis.circle") }
        }
        .tint(Color(red: 0.12, green: 0.44, blue: 0.36))
    }
}
