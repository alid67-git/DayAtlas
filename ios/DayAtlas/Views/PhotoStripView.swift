import PhotosUI
import SwiftUI
import UIKit

/// Up to 3 day photos — picker / camera / delete (Android PhotoStore UI).
struct PhotoStripView: View {
    let dateIso: String
    var photos: [String]
    var onChanged: () -> Void

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var previewName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("photos")).font(.subheadline.bold())
                Spacer()
                if photos.count < PhotoStore.maxPhotosPerDay {
                    PhotosPicker(
                        selection: $pickerItems,
                        maxSelectionCount: PhotoStore.maxPhotosPerDay - photos.count,
                        matching: .images,
                    ) {
                        Label(L10n.t("add_photo"), systemImage: "photo.on.rectangle")
                            .font(.caption)
                    }
                    Button {
                        showCamera = true
                    } label: {
                        Image(systemName: "camera")
                    }
                    .accessibilityLabel(L10n.t("add_photo"))
                }
            }

            if photos.isEmpty {
                Text("—")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(photos, id: \.self) { name in
                            ZStack(alignment: .topTrailing) {
                                if let img = PhotoStore.shared.loadThumb(dateIso: dateIso, name: name) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 72, height: 72)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .onTapGesture { previewName = name }
                                }
                                Button {
                                    PhotoStore.shared.deletePhoto(dateIso: dateIso, name: name)
                                    onChanged()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.white)
                                        .shadow(radius: 1)
                                }
                                .offset(x: 4, y: -4)
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: pickerItems) { items in
            Task { await importPickerItems(items) }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                if let image {
                    _ = PhotoStore.shared.addPhoto(dateIso: dateIso, image: image)
                    onChanged()
                }
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { previewName != nil },
            set: { if !$0 { previewName = nil } },
        )) {
            if let previewName,
               let img = PhotoStore.shared.loadFull(dateIso: dateIso, name: previewName) {
                ZStack {
                    Color.black.ignoresSafeArea()
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                    VStack {
                        HStack {
                            Spacer()
                            Button(L10n.t("close")) { self.previewName = nil }
                                .foregroundColor(.white)
                                .padding()
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private func importPickerItems(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                _ = PhotoStore.shared.addPhoto(dateIso: dateIso, image: image)
            }
        }
        await MainActor.run {
            pickerItems = []
            onChanged()
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onImage: (UIImage?) -> Void
        init(onImage: @escaping (UIImage?) -> Void) { self.onImage = onImage }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
            onImage(nil)
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any],
        ) {
            let image = info[.originalImage] as? UIImage
            picker.dismiss(animated: true)
            onImage(image)
        }
    }
}
