import SwiftUI

/// Android bottom nav: Daily / Stats / Routes / More.
struct RootTabView: View {
    var body: some View {
        TabView {
            DailyView()
                .tabItem { Label("Günlük", systemImage: "map") }
            StatsView()
                .tabItem { Label("İstatistik", systemImage: "chart.bar") }
            RoutesView()
                .tabItem { Label("Rotalar", systemImage: "figure.walk") }
            MoreView()
                .tabItem { Label("Diğer", systemImage: "ellipsis.circle") }
        }
        .tint(Color(red: 0.12, green: 0.44, blue: 0.36))
    }
}
