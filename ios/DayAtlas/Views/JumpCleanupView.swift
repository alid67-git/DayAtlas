import SwiftUI

/// Lists GPS jumps for a day; tap to delete (Android JumpCleanupDialog).
struct JumpCleanupView: View {
    let dateIso: String
    var onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var jumps: [JumpFilter.Jump] = []
    @State private var pendingDelete: JumpFilter.Jump?

    var body: some View {
        NavigationStack {
            List {
                if jumps.isEmpty {
                    Text("Atlama yok")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(jumps) { jump in
                        Button {
                            pendingDelete = jump
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(timeLabel(jump.point.timeMillis)).font(.headline)
                                Text("\(DayTitle.formatDistance(jump.distanceMeters)) · \(SpeedStats.formatSpeed(jump.speedKmh))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("GPS atlamaları (\(jumps.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("close")) { dismiss() }
                }
            }
            .onAppear { reload() }
            .alert("Noktayı sil?", isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } },
            )) {
                Button("Sil", role: .destructive) {
                    if let jump = pendingDelete {
                        _ = DayStore.shared.removePointAt(dateIso: dateIso, index: jump.index)
                        pendingDelete = nil
                        onChanged()
                        reload()
                    }
                }
                Button(L10n.t("cancel"), role: .cancel) { pendingDelete = nil }
            } message: {
                if let jump = pendingDelete {
                    Text("\(timeLabel(jump.point.timeMillis)) — \(DayTitle.formatDistance(jump.distanceMeters))")
                }
            }
        }
    }

    private func reload() {
        // Indices must match the on-disk point list (Android JumpCleanupDialog).
        let points = DayStore.shared.load(dateIso)?.points ?? []
        jumps = JumpFilter.findJumps(points)
    }

    private func timeLabel(_ millis: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(millis) / 1000.0)
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}
