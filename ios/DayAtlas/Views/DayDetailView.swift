import SwiftUI

struct DayDetailView: View {
    let dateIso: String
    @State private var record: DayRecord = DayRecord.empty(dateIso: "", title: "")
    @State private var showShare = false
    @State private var showNote = false
    @State private var noteDraft = ""
    @State private var editingDwell: DwellStops.Stop?
    @State private var editingPoint: PointEdit?
    @State private var showDwellStops = AppPrefs.shared.showDwellStops
    @State private var showJumps = false
    @State private var jumpPendingDelete: JumpFilter.Jump?

    private var dwells: [DwellStops.Stop] {
        showDwellStops ? DwellStops.find(points: record.points) : []
    }
    private var jumps: [JumpFilter.Jump] { JumpFilter.findJumps(record.points) }
    private var noteKeys: [Int64] {
        Array(Set(record.dwellNotes.keys).union(record.dwellPhotos.keys))
    }

    var body: some View {
        VStack(spacing: 0) {
            RouteMapView(
                points: record.points,
                dwellStops: dwells,
                jumps: jumps,
                noteKeys: noteKeys,
                fitKey: dateIso,
                onDwellTap: { editingDwell = $0 },
                onJumpTap: { jumpPendingDelete = $0 },
                onPointTap: { editingPoint = PointEdit(point: $0) },
            )
            .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(DayTitle.formatDistance(record.distanceMeters)).bold()
                    Spacer()
                    Text("\(record.points.count) \(L10n.t("points").lowercased())").foregroundColor(.secondary)
                }
                Text("\(L10n.t("last_point")) \(lastPointText) · \(L10n.t("gps")) \(record.checkCount)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if !record.relocationHold.isEmpty {
                    Text("Yeni yer doğrulanıyor (\(record.relocationHold.count)/\(RelocationConfirm.requiredFixes))")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                let speed = SpeedStats.compute(record.points)
                Text("\(L10n.t("max_speed")) \(SpeedStats.formatSpeed(speed.maxSpeedKmh)) · \(L10n.t("avg_speed")) \(SpeedStats.formatSpeed(speed.avgSpeedKmh)) · \(SpeedStats.formatActive(speed.activeMillis))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let note = record.note, !note.isEmpty {
                    Text(note).font(.footnote)
                }
                PhotoStripView(dateIso: dateIso, photos: record.photos) {
                    reload()
                }
                if !dwells.isEmpty {
                    Text("\(L10n.t("dwell_stops")): \(dwells.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                if !jumps.isEmpty {
                    Button("GPS atlamaları (\(jumps.count))") { showJumps = true }
                        .font(.caption)
                }
            }
            .padding()
        }
        .navigationTitle(record.title.isEmpty ? dateIso : record.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    noteDraft = record.note ?? ""
                    showNote = true
                } label: {
                    Image(systemName: "note.text")
                }
                Button {
                    showShare = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [DayStore.shared.gpxURL(for: dateIso)])
        }
        .sheet(isPresented: $showNote) {
            NavigationStack {
                TextEditor(text: $noteDraft)
                    .padding()
                    .navigationTitle(L10n.t("day_note"))
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L10n.t("cancel")) { showNote = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button(L10n.t("save")) {
                                DayStore.shared.updateNote(dateIso: dateIso, note: noteDraft)
                                showNote = false
                                reload()
                            }
                        }
                    }
            }
        }
        .sheet(item: $editingDwell) { stop in
            TrackNoteEditor.forDwell(dateIso: dateIso, stop: stop) { reload() }
        }
        .sheet(item: $editingPoint) { item in
            TrackNoteEditor.forPoint(dateIso: dateIso, point: item.point) { reload() }
        }
        .sheet(isPresented: $showJumps) {
            JumpCleanupView(dateIso: dateIso) { reload() }
        }
        .alert("Atlama noktasını sil?", isPresented: Binding(
            get: { jumpPendingDelete != nil },
            set: { if !$0 { jumpPendingDelete = nil } },
        )) {
            Button("Sil", role: .destructive) {
                if let jump = jumpPendingDelete {
                    _ = DayStore.shared.removePointAt(dateIso: dateIso, index: jump.index)
                    jumpPendingDelete = nil
                    reload()
                }
            }
            Button(L10n.t("cancel"), role: .cancel) { jumpPendingDelete = nil }
        }
        .onAppear { reload() }
        .onReceive(NotificationCenter.default.publisher(for: .dayAtlasPointSaved)) { _ in
            reload()
        }
    }

    private var lastPointText: String {
        guard let last = record.points.last else { return "—" }
        let millis = max(last.timeMillis, last.lastTimeMillis)
        let date = Date(timeIntervalSince1970: Double(millis) / 1000.0)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func reload() {
        record = DayStore.shared.loadOrEmpty(dateIso)
        showDwellStops = AppPrefs.shared.showDwellStops
        if !FileManager.default.fileExists(atPath: DayStore.shared.gpxURL(for: dateIso).path) {
            DayJson.writeAtomic(DayJson.toGpx(record), to: DayStore.shared.gpxURL(for: dateIso))
        }
    }
}
