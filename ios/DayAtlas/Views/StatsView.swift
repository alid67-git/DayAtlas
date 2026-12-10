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
                    summaryCard("Gün", "\(days.count)")
                    summaryCard("Mesafe", DayTitle.formatDistance(summary.distance))
                    summaryCard("Nokta", "\(summary.points)")
                    summaryCard("Ort. hız", SpeedStats.formatSpeed(summary.avgSpeed))
                }
                .padding(.horizontal)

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
            .navigationTitle("İstatistik")
            .onAppear { reload() }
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

    private func summarize(_ days: [DayRecord]) -> (distance: Double, points: Int, avgSpeed: Double) {
        let distance = days.reduce(0.0) { $0 + $1.distanceMeters }
        let points = days.reduce(0) { $0 + $1.points.count }
        let speeds = days.map { SpeedStats.compute($0.points).avgSpeedKmh }.filter { $0 > 0 }
        let avg = speeds.isEmpty ? 0 : speeds.reduce(0, +) / Double(speeds.count)
        return (distance, points, avg)
    }
}
