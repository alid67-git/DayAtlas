import SwiftUI

struct DayDetailView: View {
    let dateIso: String
    @State private var record: DayRecord = DayRecord.empty(dateIso: "", title: "")
    @State private var showShare = false
    @State private var showNote = false
    @State private var noteDraft = ""

    var body: some View {
        VStack(spacing: 0) {
            RouteMapView(points: record.points)
                .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(DayTitle.formatDistance(record.distanceMeters)).bold()
                    Spacer()
                    Text("\(record.points.count) nokta").foregroundColor(.secondary)
                }
                let speed = SpeedStats.compute(record.points)
                Text("Max \(SpeedStats.formatSpeed(speed.maxSpeedKmh)) · Ort \(SpeedStats.formatSpeed(speed.avgSpeedKmh)) · \(SpeedStats.formatActive(speed.activeMillis))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let note = record.note, !note.isEmpty {
                    Text(note).font(.footnote)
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
                    .navigationTitle("Gün notu")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Vazgeç") { showNote = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Kaydet") {
                                DayStore.shared.updateNote(dateIso: dateIso, note: noteDraft)
                                showNote = false
                                reload()
                            }
                        }
                    }
            }
        }
        .onAppear { reload() }
    }

    private func reload() {
        record = DayStore.shared.loadOrEmpty(dateIso)
        if !FileManager.default.fileExists(atPath: DayStore.shared.gpxURL(for: dateIso).path) {
            DayJson.writeAtomic(DayJson.toGpx(record), to: DayStore.shared.gpxURL(for: dateIso))
        }
    }
}
