import SwiftUI

/// Android Daily tab: day chrome, stats, map, start/stop / daily-mode status.
struct DailyView: View {
    @ObservedObject private var locationTracker = LocationTracker.shared
    @State private var selectedDay = LocalDay.today()
    @State private var record: DayRecord = DayStore.shared.loadToday()
    @State private var trackingEnabled = AppPrefs.shared.trackingEnabled
    @State private var dailyMode = AppPrefs.shared.dailyMode
    @State private var showNoteEditor = false
    @State private var noteDraft = ""
    @State private var mapFullscreen = false

    private var today: LocalDay { LocalDay.today() }
    private var isToday: Bool { selectedDay == today }
    private var recording: Bool { dailyMode || trackingEnabled }
    private var speed: SpeedStats.Stats { SpeedStats.compute(record.points) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                statsStrip
                mapSection
                controls
            }
            .navigationTitle("DayAtlas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        noteDraft = record.note ?? ""
                        showNoteEditor = true
                    } label: {
                        Image(systemName: record.note == nil ? "note.text" : "note.text.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $showNoteEditor) {
                noteSheet
            }
            .fullScreenCover(isPresented: $mapFullscreen) {
                fullscreenMap
            }
        }
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .dayAtlasPointSaved)) { _ in
            if isToday { refresh() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button { shiftDay(-1) } label: {
                    Image(systemName: "chevron.left.circle.fill").font(.title2)
                }
                Spacer()
                VStack(spacing: 2) {
                    Text(record.title).font(.headline)
                    Text(statusText)
                        .font(.caption)
                        .foregroundColor(recording && isToday ? .green : .secondary)
                }
                Spacer()
                Button { shiftDay(1) } label: {
                    Image(systemName: "chevron.right.circle.fill").font(.title2)
                }
                .disabled(selectedDay.shifting(days: 1) > today)
            }
            if !isToday {
                Button("Bugüne dön") {
                    selectedDay = today
                    refresh()
                }
                .font(.caption)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var statsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                statCard("Mesafe", record.points.isEmpty ? "—" : DayTitle.formatDistance(record.distanceMeters))
                statCard("Son nokta", lastPointText)
                statCard("Nokta", "\(record.points.count)")
                statCard("GPS", "\(record.checkCount)")
                statCard("Max hız", SpeedStats.formatSpeed(speed.maxSpeedKmh))
                statCard("Ort. hız", SpeedStats.formatSpeed(speed.avgSpeedKmh))
                statCard("Aktif", SpeedStats.formatActive(speed.activeMillis))
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundColor(.secondary)
            Text(value).font(.subheadline).bold()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var mapSection: some View {
        ZStack(alignment: .topTrailing) {
            if record.points.isEmpty {
                Color(.secondarySystemBackground)
                    .overlay {
                        Text(isToday ? "Henüz nokta yok — hareket edin veya bekleyin." : "Bu günde kayıt yok.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
            } else {
                RouteMapView(points: record.points, followsUser: isToday && recording)
            }
            Button {
                mapFullscreen = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .padding(10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let note = record.note, !note.isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            if isToday {
                if dailyMode {
                    Text("Günlük mod açıkken kayıt sessizce devam eder. Durdurmak için Ayarlar'dan günlük modu kapatın.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    Button(trackingEnabled ? "Durdur" : "Başlat") { toggleTracking() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.12, green: 0.44, blue: 0.36))
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
    }

    private var noteSheet: some View {
        NavigationStack {
            TextEditor(text: $noteDraft)
                .padding()
                .navigationTitle("Gün notu")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Vazgeç") { showNoteEditor = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kaydet") {
                            DayStore.shared.updateNote(dateIso: record.date, note: noteDraft)
                            showNoteEditor = false
                            refresh()
                        }
                    }
                }
        }
    }

    private var fullscreenMap: some View {
        NavigationStack {
            RouteMapView(points: record.points)
                .ignoresSafeArea()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { mapFullscreen = false }
                    }
                    ToolbarItem(placement: .principal) {
                        Text(record.title).font(.headline)
                    }
                }
        }
    }

    private var statusText: String {
        if !isToday { return "Geçmiş gün" }
        if dailyMode { return "Günlük mod — otomatik kayıt" }
        return trackingEnabled ? "Kayıt açık" : "Kayıt kapalı"
    }

    private var lastPointText: String {
        guard let last = record.points.last else { return "—" }
        let date = Date(timeIntervalSince1970: Double(last.timeMillis) / 1000.0)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func shiftDay(_ delta: Int) {
        let next = selectedDay.shifting(days: delta)
        if next > today { return }
        selectedDay = next
        refresh()
    }

    private func toggleTracking() {
        if trackingEnabled {
            TrackingController.stop()
        } else {
            LocationTracker.shared.requestWhenInUseAuthorization()
            TrackingController.start()
        }
        refresh()
    }

    private func refresh() {
        record = DayStore.shared.loadOrEmpty(selectedDay.iso)
        trackingEnabled = AppPrefs.shared.trackingEnabled
        dailyMode = AppPrefs.shared.dailyMode
        if dailyMode && isToday {
            LocationTracker.shared.requestWhenInUseAuthorization()
        }
    }
}

extension LocalDay: Comparable {
    static func < (lhs: LocalDay, rhs: LocalDay) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}
