import PhotosUI
import SwiftUI
import UIKit

/// Note + optional photo for a dwell or any track point (Android PointNoteDialog).
struct TrackNoteEditor: View {
    let dateIso: String
    let noteKey: Int64
    let title: String
    let summary: String
    var onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var note: String = ""
    @State private var photoName: String?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Section(L10n.t("dwell_note")) {
                    TextEditor(text: $note)
                        .frame(minHeight: 100)
                }
                Section(L10n.t("dwell_photo")) {
                    if let photoName,
                       let img = PhotoStore.shared.loadThumb(dateIso: dateIso, name: photoName) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 160)
                        Button(role: .destructive) {
                            PhotoStore.shared.deletePhoto(dateIso: dateIso, name: photoName)
                            self.photoName = nil
                        } label: {
                            Text("Fotoğrafı kaldır")
                        }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label(L10n.t("add_photo"), systemImage: "photo")
                    }
                    Button {
                        showCamera = true
                    } label: {
                        Label(L10n.t("add_photo"), systemImage: "camera")
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("save")) { save() }
                }
            }
            .onAppear {
                let record = DayStore.shared.load(dateIso)
                note = record?.dwellNotes[noteKey] ?? ""
                photoName = record?.dwellPhotos[noteKey]
            }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data),
                       let name = PhotoStore.shared.importDwellPhoto(dateIso: dateIso, image: image) {
                        await MainActor.run {
                            photoName = name
                            pickerItem = nil
                        }
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { image in
                    if let image,
                       let name = PhotoStore.shared.importDwellPhoto(dateIso: dateIso, image: image) {
                        photoName = name
                    }
                }
            }
        }
    }

    private func save() {
        DayStore.shared.setDwellNote(dateIso: dateIso, key: noteKey, note: note)
        DayStore.shared.setDwellPhoto(dateIso: dateIso, key: noteKey, fileName: photoName)
        onDone()
        dismiss()
    }
}

extension TrackNoteEditor {
    static func forDwell(dateIso: String, stop: DwellStops.Stop, onDone: @escaping () -> Void) -> TrackNoteEditor {
        let mins = max(1, stop.durationMillis / 60_000)
        return TrackNoteEditor(
            dateIso: dateIso,
            noteKey: stop.noteKey,
            title: L10n.t("dwell_stops"),
            summary: "\(mins) dk · \(String(format: "%.5f", stop.lat)), \(String(format: "%.5f", stop.lon))",
            onDone: onDone,
        )
    }

    static func forPoint(dateIso: String, point: TrackPoint, onDone: @escaping () -> Void) -> TrackNoteEditor {
        let date = Date(timeIntervalSince1970: Double(point.timeMillis) / 1000.0)
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return TrackNoteEditor(
            dateIso: dateIso,
            noteKey: point.timeMillis,
            title: "Nokta notu",
            summary: f.string(from: date),
            onDone: onDone,
        )
    }
}
