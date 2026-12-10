import UIKit

/// Mirrors Android PhotoStore — up to 3 downsized JPEGs per day + thumbs.
final class PhotoStore {
    static let shared = PhotoStore()
    static let maxPhotosPerDay = 3
    private static let fullMax: CGFloat = 1280
    private static let thumbMax: CGFloat = 320

    private let fileManager = FileManager.default

    func photosDir(dateIso: String) -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("photos/\(dateIso)", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func fullURL(dateIso: String, name: String) -> URL {
        photosDir(dateIso: dateIso).appendingPathComponent(name)
    }

    func thumbURL(dateIso: String, name: String) -> URL {
        photosDir(dateIso: dateIso).appendingPathComponent(thumbName(name))
    }

    private func thumbName(_ name: String) -> String {
        let base = (name as NSString).deletingPathExtension
        return "\(base)_thumb.jpg"
    }

    @discardableResult
    func addPhoto(dateIso: String, image: UIImage) -> Bool {
        let existing = DayStore.shared.load(dateIso)?.photos ?? []
        guard existing.count < Self.maxPhotosPerDay else { return false }
        guard let full = scaled(image, maxSide: Self.fullMax),
              let fullData = full.jpegData(compressionQuality: 0.75) else {
            return false
        }
        let name = "\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        let fullURL = fullURL(dateIso: dateIso, name: name)
        do {
            try fullData.write(to: fullURL, options: .atomic)
            if let thumb = scaled(full, maxSide: Self.thumbMax),
               let thumbData = thumb.jpegData(compressionQuality: 0.6) {
                try thumbData.write(to: thumbURL(dateIso: dateIso, name: name), options: .atomic)
            }
            DayStore.shared.setPhotos(dateIso: dateIso, photos: existing + [name])
            return true
        } catch {
            try? fileManager.removeItem(at: fullURL)
            return false
        }
    }

    func importDwellPhoto(dateIso: String, image: UIImage) -> String? {
        guard let full = scaled(image, maxSide: Self.fullMax),
              let fullData = full.jpegData(compressionQuality: 0.75) else {
            return nil
        }
        let name = "\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        do {
            try fullData.write(to: fullURL(dateIso: dateIso, name: name), options: .atomic)
            if let thumb = scaled(full, maxSide: Self.thumbMax),
               let thumbData = thumb.jpegData(compressionQuality: 0.6) {
                try thumbData.write(to: thumbURL(dateIso: dateIso, name: name), options: .atomic)
            }
            return name
        } catch {
            return nil
        }
    }

    func deletePhoto(dateIso: String, name: String) {
        try? fileManager.removeItem(at: fullURL(dateIso: dateIso, name: name))
        try? fileManager.removeItem(at: thumbURL(dateIso: dateIso, name: name))
        let remaining = (DayStore.shared.load(dateIso)?.photos ?? []).filter { $0 != name }
        DayStore.shared.setPhotos(dateIso: dateIso, photos: remaining)
    }

    func loadThumb(dateIso: String, name: String) -> UIImage? {
        let thumb = thumbURL(dateIso: dateIso, name: name)
        if let img = UIImage(contentsOfFile: thumb.path) { return img }
        return UIImage(contentsOfFile: fullURL(dateIso: dateIso, name: name).path)
    }

    func loadFull(dateIso: String, name: String) -> UIImage? {
        UIImage(contentsOfFile: fullURL(dateIso: dateIso, name: name).path)
    }

    private func scaled(_ image: UIImage, maxSide: CGFloat) -> UIImage? {
        let size = image.size
        let longSide = max(size.width, size.height)
        guard longSide > maxSide, longSide > 0 else { return image }
        let scale = maxSide / longSide
        let newSize = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}
