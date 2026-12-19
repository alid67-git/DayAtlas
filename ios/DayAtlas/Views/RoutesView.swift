import SwiftUI

struct RoutesView: View {
    @State private var days: [DayRecord] = []
    @State private var shareURL: URL?
    @State private var showShare = false
    @State private var pendingDelete: DayRecord?

    var body: some View {
        NavigationStack {
            List {
                ForEach(days.reversed(), id: \.date) { day in
                    NavigationLink {
                        DayDetailView(dateIso: day.date)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(day.title).font(.headline)
                            HStack {
                                Text(DayTitle.formatDistance(day.distanceMeters))
                                Text("·")
                                Text("\(day.points.count) nokta")
                                if day.note != nil {
                                    Image(systemName: "note.text")
                                }
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            pendingDelete = day
                        } label: {
                            Label("Sil", systemImage: "trash")
                        }
                        Button {
                            shareDay(day)
                        } label: {
                            Label("GPX", systemImage: "square.and.arrow.up")
                        }
                        .tint(Color(red: 0.12, green: 0.44, blue: 0.36))
                    }
                }
            }
            .navigationTitle("Rotalar")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Son 7 günü GPX paylaş") { shareRange(days: 7) }
                        Button("Son 30 günü GPX paylaş") { shareRange(days: 30) }
                        Button("Tüm günleri GPX paylaş") { shareRange(days: nil) }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $showShare) {
                if let shareURL {
                    ShareSheet(items: [shareURL])
                }
            }
            .overlay {
                if days.isEmpty {
                    Text("Henüz rota yok.")
                        .foregroundColor(.secondary)
                }
            }
            .onAppear { reload() }
            .onReceive(NotificationCenter.default.publisher(for: .dayAtlasDaysDidChange)) { _ in
                reload()
            }
            .alert("Bu gün silinsin mi?", isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } },
            )) {
                Button("Sil", role: .destructive) {
                    if let day = pendingDelete {
                        DayStore.shared.deleteDay(day.date)
                        pendingDelete = nil
                        reload()
                        NotificationCenter.default.post(name: .dayAtlasDaysDidChange, object: nil)
                    }
                }
                Button("Vazgeç", role: .cancel) { pendingDelete = nil }
            } message: {
                Text(pendingDelete.map { "\($0.title) · \(DayTitle.formatDistance($0.distanceMeters))" } ?? "")
            }
        }
    }

    private func reload() {
        days = DayStore.shared.listDates().compactMap { DayStore.shared.load($0) }
    }

    private func shareDay(_ day: DayRecord) {
        let url = DayStore.shared.gpxURL(for: day.date)
        if !FileManager.default.fileExists(atPath: url.path) {
            DayJson.writeAtomic(DayJson.toGpx(day), to: url)
        }
        shareURL = url
        showShare = true
    }

    private func shareRange(days count: Int?) {
        let today = LocalDay.today()
        let selected: [DayRecord]
        if let count {
            let start = today.shifting(days: -(count - 1)).iso
            selected = days.filter { $0.date >= start }
        } else {
            selected = days
        }
        guard !selected.isEmpty else { return }
        var combined = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        combined += "<gpx version=\"1.1\" creator=\"DayAtlas\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
        for day in selected {
            let inner = DayJson.toGpx(day)
            if let range = inner.range(of: "<trk>"),
               let end = inner.range(of: "</trk>") {
                combined += String(inner[range.lowerBound..<end.upperBound]) + "\n"
            }
        }
        combined += "</gpx>\n"
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("DayAtlas-range.gpx")
        try? combined.write(to: tmp, atomically: true, encoding: .utf8)
        shareURL = tmp
        showShare = true
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
