import Foundation

/// iOS counterpart of Android DriveFolderBackup — copies day GPX (+ photos)
/// into a user-picked folder via security-scoped bookmark (Files / iCloud Drive).
enum FolderBackup {
    struct Result {
        let ok: Bool
        let uploaded: Int
        let message: String?
    }

    static func hasFolder(_ prefs: AppPrefs = .shared) -> Bool {
        prefs.backupFolderBookmark != nil
    }

    static func folderSummary(_ prefs: AppPrefs = .shared) -> String? {
        guard let url = resolveFolderURL(prefs) else { return nil }
        defer { url.stopAccessingSecurityScopedResource() }
        return url.lastPathComponent
    }

    /// Persist a security-scoped bookmark for the picked directory.
    static func takeFolder(_ url: URL, prefs: AppPrefs = .shared) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(
            options: .minimalBookmark,
            includingResourceValuesForKeys: nil,
            relativeTo: nil,
        )
        prefs.backupFolderBookmark = data
        prefs.initialBackupDone = false
    }

    static func clearFolder(prefs: AppPrefs = .shared) {
        prefs.backupFolderBookmark = nil
        prefs.lastBackupDay = nil
        prefs.initialBackupDone = false
        prefs.backupEnabled = false
    }

    static func maybeRunDaily(prefs: AppPrefs = .shared, onDone: (() -> Void)? = nil) {
        guard prefs.backupEnabled, hasFolder(prefs) else {
            onDone?()
            return
        }
        let today = LocalDay.today().iso
        if prefs.lastBackupDay == today {
            onDone?()
            return
        }
        let fullScan = !prefs.initialBackupDone
        DispatchQueue.global(qos: .utility).async {
            _ = run(fullScan: fullScan, prefs: prefs)
            DispatchQueue.main.async { onDone?() }
        }
    }

    static func runNow(prefs: AppPrefs = .shared, onDone: @escaping (Result) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let result = run(fullScan: true, prefs: prefs)
            DispatchQueue.main.async { onDone(result) }
        }
    }

    /// Restore day GPX/JSON files that exist in the backup folder but not locally
    /// (or overwrite when the caller passes through DayRestore conflict UI).
    static func scanRestoreCandidates(prefs: AppPrefs = .shared) -> [DayRestore.Candidate] {
        guard let folder = resolveFolderURL(prefs) else { return [] }
        defer { folder.stopAccessingSecurityScopedResource() }
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
        )) ?? []
        let dayFiles = urls.filter {
            let name = $0.lastPathComponent
            return name.hasSuffix(".gpx") || name.hasSuffix(".json")
        }
        return DayRestore.candidates(fromFileURLs: dayFiles)
    }

    @discardableResult
    private static func run(fullScan: Bool, prefs: AppPrefs) -> Result {
        guard let folder = resolveFolderURL(prefs) else {
            return Result(ok: false, uploaded: 0, message: "Yedek klasörü yok")
        }
        defer { folder.stopAccessingSecurityScopedResource() }

        let store = DayStore.shared
        let dates: [String]
        if fullScan {
            dates = store.listDates()
        } else {
            dates = [LocalDay.today().iso]
        }

        var uploaded = 0
        do {
            let existing = try Set(
                FileManager.default.contentsOfDirectory(atPath: folder.path)
                    .filter { $0.hasSuffix(".gpx") },
            )
            for date in dates {
                let gpxName = "\(date).gpx"
                if existing.contains(gpxName) { continue }
                let src = store.gpxURL(for: date)
                guard FileManager.default.fileExists(atPath: src.path) else { continue }
                let dest = folder.appendingPathComponent(gpxName)
                try FileManager.default.copyItem(at: src, to: dest)
                uploaded += 1

                // Also copy day photos if present (once).
                let photoDir = PhotoStore.shared.photosDir(dateIso: date)
                if let names = try? FileManager.default.contentsOfDirectory(atPath: photoDir.path) {
                    let dayFolder = folder.appendingPathComponent("photos/\(date)", isDirectory: true)
                    try? FileManager.default.createDirectory(at: dayFolder, withIntermediateDirectories: true)
                    for name in names where name.hasSuffix(".jpg") && !name.contains("_thumb") {
                        let photoDest = dayFolder.appendingPathComponent(name)
                        if FileManager.default.fileExists(atPath: photoDest.path) { continue }
                        try? FileManager.default.copyItem(
                            at: photoDir.appendingPathComponent(name),
                            to: photoDest,
                        )
                    }
                }
            }
            prefs.lastBackupDay = LocalDay.today().iso
            prefs.initialBackupDone = true
            return Result(ok: true, uploaded: uploaded, message: nil)
        } catch {
            return Result(ok: false, uploaded: uploaded, message: error.localizedDescription)
        }
    }

    private static func resolveFolderURL(_ prefs: AppPrefs) -> URL? {
        guard let data = prefs.backupFolderBookmark else { return nil }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &stale,
        ) else {
            return nil
        }
        if stale {
            if let refreshed = try? url.bookmarkData(
                options: .minimalBookmark,
                includingResourceValuesForKeys: nil,
                relativeTo: nil,
            ) {
                prefs.backupFolderBookmark = refreshed
            }
        }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }
}
