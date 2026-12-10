import SwiftUI

enum StatsRange: String, CaseIterable, Identifiable {
    case today, week, month30, thisMonth, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return "Bugün"
        case .week: return "7 gün"
        case .month30: return "30 gün"
        case .thisMonth: return "Bu ay"
        case .all: return "Tümü"
        }
    }
}

struct StatsView: View {
    @State private var range: StatsRange = .week
    @State private var days: [DayRecord] = []

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(StatsRange.allCases) { r in
                            Button(r.title) {
                                range = r
                                reload()
                            }
                            .buttonStyle(.bordered)
                            .tint(range == r ? Color(red: 0.12, green: 0.44, blue: 0.36) : .secondary)
                        }
                    }
                    .padding(.horizontal)
                }

                let summary = summarize(days)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    summaryCard("Gün", "\(summary.dayCount)")
                    summaryCard("Mesafe", DayTitle.formatDistance(summary.distance))
                    summaryCard("Nokta", "\(summary.points)")
                    summaryCard("Max hız", SpeedStats.formatSpeed(summary.maxSpeed))
                    summaryCard("Ort. hız", SpeedStats.formatSpeed(summary.avgSpeed))
                    summaryCard("Aktif", SpeedStats.formatActive(summary.activeMillis))
                }
                .padding(.horizontal)

                if let best = summary.bestDayIso, let bestDay = days.first(where: { $0.date == best }) {
                    Text("En iyi gün: \(bestDay.title) · \(DayTitle.formatDistance(summary.bestDistance))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)
                }

                List(days.reversed(), id: \.date) { day in
                    NavigationLink {
                        DayDetailView(dateIso: day.date)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(day.title).font(.subheadline).bold()
                                Text("\(day.points.count) nokta")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(DayTitle.formatDistance(day.distanceMeters))
                                .font(.subheadline)
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle(L10n.t("tab_stats"))
            .onAppear { reload() }
            .onReceive(NotificationCenter.default.publisher(for: .dayAtlasDaysDidChange)) { _ in
                reload()
            }
        }
    }

    private func summaryCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value).font(.title3).bold()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func reload() {
        let all = DayStore.shared.listDates().compactMap { DayStore.shared.load($0) }
        let today = LocalDay.today()
        switch range {
        case .today:
            days = all.filter { $0.date == today.iso }
        case .week:
            let start = today.shifting(days: -6).iso
            days = all.filter { $0.date >= start }
        case .month30:
            let start = today.shifting(days: -29).iso
            days = all.filter { $0.date >= start }
        case .thisMonth:
            let prefix = String(format: "%04d-%02d", today.year, today.month)
            days = all.filter { $0.date.hasPrefix(prefix) }
        case .all:
            days = all
        }
    }

    private func summarize(_ days: [DayRecord]) -> (
        dayCount: Int,
        distance: Double,
        points: Int,
        maxSpeed: Double,
        avgSpeed: Double,
        activeMillis: Int64,
        bestDayIso: String?,
        bestDistance: Double,
    ) {
        let distance = days.reduce(0.0) { $0 + $1.distanceMeters }
        let points = days.reduce(0) { $0 + $1.points.count }
        var maxSpeed = 0.0
        var active: Int64 = 0
        var avgParts: [Double] = []
        var bestIso: String?
        var bestDist = 0.0
        for day in days {
            let s = SpeedStats.compute(day.points)
            maxSpeed = max(maxSpeed, s.maxSpeedKmh)
            active += s.activeMillis
            if s.avgSpeedKmh > 0 { avgParts.append(s.avgSpeedKmh) }
            if day.distanceMeters > bestDist {
                bestDist = day.distanceMeters
                bestIso = day.date
            }
        }
        let avg = avgParts.isEmpty ? 0 : avgParts.reduce(0, +) / Double(avgParts.count)
        return (days.count, distance, points, maxSpeed, avg, active, bestIso, bestDist)
    }
}
