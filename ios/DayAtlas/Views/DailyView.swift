import SwiftUI

/// Android Daily tab: day chrome, stats, map, photos, dwells, start/stop.
struct DailyView: View {
    @ObservedObject private var locationTracker = LocationTracker.shared
    @State private var selectedDay = LocalDay.today()
    @State private var record: DayRecord = DayStore.shared.loadToday()
    @State private var trackingEnabled = AppPrefs.shared.trackingEnabled
    @State private var dailyMode = AppPrefs.shared.dailyMode
    @State private var showNoteEditor = false
    @State private var noteDraft = ""
    @State private var mapFullscreen = false
    @State private var editingDwell: DwellStops.Stop?
    @State private var showDwellStops = AppPrefs.shared.showDwellStops
    @State private var showJumps = false
    @State private var jumpPendingDelete: JumpFilter.Jump?

    private var today: LocalDay { LocalDay.today() }
    private var isToday: Bool { selectedDay == today }
    private var recording: Bool { dailyMode || trackingEnabled }
    private var displayPoints: [TrackPoint] { TrackHeal.withoutReconnectTeleports(record.points) }
    private var speed: SpeedStats.Stats { SpeedStats.compute(displayPoints) }
    private var dwells: [DwellStops.Stop] {
        showDwellStops ? DwellStops.find(points: record.points) : []
    }
    private var jumps: [JumpFilter.Jump] { JumpFilter.findJumps(record.points) }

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
            .sheet(item: $editingDwell) { stop in
                DwellStopEditor(dateIso: record.date, stop: stop) {
                    refresh()
                }
            }
            .sheet(isPresented: $showJumps) {
                JumpCleanupView(dateIso: record.date) { refresh() }
            }
            .alert("Atlama noktasını sil?", isPresented: Binding(
                get: { jumpPendingDelete != nil },
                set: { if !$0 { jumpPendingDelete = nil } },
            )) {
                Button("Sil", role: .destructive) {
                    if let jump = jumpPendingDelete {
                        _ = DayStore.shared.removePointAt(dateIso: record.date, index: jump.index)
                        jumpPendingDelete = nil
                        refresh()
                    }
                }
                Button(L10n.t("cancel"), role: .cancel) { jumpPendingDelete = nil }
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
                Button(L10n.t("go_today")) {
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
                statCard(L10n.t("distance"), displayPoints.isEmpty ? "—" : DayTitle.formatDistance(Geo.pathLengthMeters(displayPoints)))
                statCard(L10n.t("last_point"), lastPointText)
                statCard(L10n.t("points"), "\(record.points.count)")
                statCard(L10n.t("gps"), "\(record.checkCount)")
                statCard(L10n.t("max_speed"), SpeedStats.formatSpeed(speed.maxSpeedKmh))
                statCard(L10n.t("avg_speed"), SpeedStats.formatSpeed(speed.avgSpeedKmh))
                statCard(L10n.t("active"), SpeedStats.formatActive(speed.activeMillis))
                if !jumps.isEmpty {
                    Button {
                        showJumps = true
                    } label: {
                        statCard("Atlama", "\(jumps.count)")
                    }
                    .buttonStyle(.plain)
                }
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
                        Text(isToday ? L10n.t("no_points_today") : L10n.t("no_points_day"))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
            } else {
                RouteMapView(
                    points: record.points,
                    dwellStops: dwells,
                    jumps: jumps,
                    followsUser: isToday && recording,
                    onDwellTap: { editingDwell = $0 },
                    onJumpTap: { jumpPendingDelete = $0 },
                )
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
            PhotoStripView(dateIso: record.date, photos: record.photos) {
                refresh()
            }

            if !dwells.isEmpty {
                Text("\(L10n.t("dwell_stops")): \(dwells.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if let note = record.note, !note.isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            if isToday {
                if dailyMode {
                    Text(L10n.t("daily_recording"))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    Button(trackingEnabled ? L10n.t("stop") : L10n.t("start")) { toggleTracking() }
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
                .navigationTitle(L10n.t("day_note"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.t("cancel")) { showNoteEditor = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.t("save")) {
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
            RouteMapView(
                points: record.points,
                dwellStops: dwells,
                jumps: jumps,
                onDwellTap: { editingDwell = $0 },
                onJumpTap: { jumpPendingDelete = $0 },
            )
            .ignoresSafeArea()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("close")) { mapFullscreen = false }
                }
                ToolbarItem(placement: .principal) {
                    Text(record.title).font(.headline)
                }
            }
        }
    }

    private var statusText: String {
        if !isToday { return L10n.t("past_day") }
        if dailyMode { return L10n.t("daily_recording") }
        return trackingEnabled ? L10n.t("recording_on") : L10n.t("recording_off")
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
        showDwellStops = AppPrefs.shared.showDwellStops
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
