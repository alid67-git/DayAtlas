import CoreLocation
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
    @State private var editingPoint: PointEdit?
    @State private var showDwellStops = AppPrefs.shared.showDwellStops
    @State private var showJumps = false
    @State private var jumpPendingDelete: JumpFilter.Jump?
    @State private var showChangelog = false
    @State private var recenterID = 0
    @State private var centerLatitude: Double?
    @State private var centerLongitude: Double?

    private var today: LocalDay { LocalDay.today() }
    private var isToday: Bool { selectedDay == today }
    private var recording: Bool { dailyMode || trackingEnabled }
    private var displayPoints: [TrackPoint] { TrackHeal.withoutReconnectTeleports(record.points) }
    private var speed: SpeedStats.Stats { SpeedStats.compute(displayPoints) }
    private var dwells: [DwellStops.Stop] {
        showDwellStops ? DwellStops.find(points: record.points) : []
    }
    private var jumps: [JumpFilter.Jump] { JumpFilter.findJumps(record.points) }
    private var noteKeys: [Int64] {
        Array(Set(record.dwellNotes.keys).union(record.dwellPhotos.keys))
    }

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
                TrackNoteEditor.forDwell(dateIso: record.date, stop: stop) { refresh() }
            }
            .sheet(item: $editingPoint) { item in
                TrackNoteEditor.forPoint(dateIso: record.date, point: item.point) { refresh() }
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
            .alert("Yenilikler — v\(appVersion)", isPresented: $showChangelog) {
                Button("Tamam") {
                    AppPrefs.shared.lastSeenBuildNoteVersion = appVersion
                }
            } message: {
                Text("SpikeConfirm + TrackHeal, GPS atlama temizleme, nokta notları, 10–300 sn aralık, klasör yedek/geri yükleme, istatistik “Bu ay”.")
            }
            .fullScreenCover(isPresented: $mapFullscreen) {
                fullscreenMap
            }
        }
        .onAppear {
            refresh()
            maybeShowChangelog()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dayAtlasPointSaved)) { _ in
            if isToday { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dayAtlasDaysDidChange)) { _ in
            refresh()
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    private func maybeShowChangelog() {
        if AppPrefs.shared.lastSeenBuildNoteVersion != appVersion {
            showChangelog = true
        }
    }

    private func openMapHit(dwell: DwellStops.Stop?, point: TrackPoint?) {
        if let dwell { editingDwell = dwell }
        else if let point { editingPoint = PointEdit(point: point) }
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
                    if isToday, !locationTracker.statusHint.isEmpty {
                        Text(locationTracker.statusHint)
                            .font(.caption2)
                            .foregroundColor(.orange)
                            .multilineTextAlignment(.center)
                    }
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
                    noteKeys: noteKeys,
                    followsUser: isToday && recording,
                    fitKey: record.date,
                    recenterID: recenterID,
                    centerLatitude: centerLatitude,
                    centerLongitude: centerLongitude,
                    onDwellTap: { openMapHit(dwell: $0, point: nil) },
                    onJumpTap: { jumpPendingDelete = $0 },
                    onPointTap: { openMapHit(dwell: nil, point: $0) },
                )
            }
            VStack(spacing: 8) {
                Button {
                    mapFullscreen = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .padding(10)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
                Button {
                    centerMapOnMe()
                } label: {
                    Image(systemName: "location.fill")
                        .padding(10)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
                .accessibilityLabel(L10n.t("map_center_here"))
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
                noteKeys: noteKeys,
                followsUser: isToday && recording,
                fitKey: record.date,
                recenterID: recenterID,
                centerLatitude: centerLatitude,
                centerLongitude: centerLongitude,
                onDwellTap: { openMapHit(dwell: $0, point: nil) },
                onJumpTap: { jumpPendingDelete = $0 },
                onPointTap: { openMapHit(dwell: nil, point: $0) },
            )
            .ignoresSafeArea()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("close")) { mapFullscreen = false }
                }
                ToolbarItem(placement: .principal) {
                    Text(record.title).font(.headline)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        centerMapOnMe()
                    } label: {
                        Image(systemName: "location.fill")
                    }
                    .accessibilityLabel(L10n.t("map_center_here"))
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
        let millis = max(last.timeMillis, last.lastTimeMillis)
        let date = Date(timeIntervalSince1970: Double(millis) / 1000.0)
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

    private func centerMapOnMe() {
        let fallback = record.points.last.map { ($0.lat, $0.lon) }
        func apply(_ coordinate: CLLocationCoordinate2D?) {
            let lat = coordinate?.latitude ?? fallback?.0
            let lon = coordinate?.longitude ?? fallback?.1
            guard let lat, let lon else { return }
            centerLatitude = lat
            centerLongitude = lon
            recenterID += 1
        }
        locationTracker.requestCoordinateForMap { coordinate in
            apply(coordinate)
        }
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

struct PointEdit: Identifiable {
    let point: TrackPoint
    var id: Int64 { point.timeMillis }
}
