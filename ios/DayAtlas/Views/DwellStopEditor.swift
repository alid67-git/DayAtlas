import PhotosUI
import SwiftUI
import UIKit

struct DwellStopEditor: View {
    let dateIso: String
    let stop: DwellStops.Stop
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
                    Text(durationText)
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
                            // Keep file cleanup; clear association.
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
            .navigationTitle(L10n.t("dwell_stops"))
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
                note = record?.dwellNotes[stop.noteKey] ?? ""
                photoName = record?.dwellPhotos[stop.noteKey]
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

    private var durationText: String {
        let mins = max(1, stop.durationMillis / 60_000)
        return "\(mins) dk · \(String(format: "%.5f", stop.lat)), \(String(format: "%.5f", stop.lon))"
    }

    private func save() {
        DayStore.shared.setDwellNote(dateIso: dateIso, key: stop.noteKey, note: note)
        DayStore.shared.setDwellPhoto(dateIso: dateIso, key: stop.noteKey, fileName: photoName)
        onDone()
        dismiss()
    }
}
