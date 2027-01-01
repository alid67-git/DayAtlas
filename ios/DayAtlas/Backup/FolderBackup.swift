import Foundation

/// Copies day GPX (+ photos) to iCloud, Google Drive, or both.
/// iCloud uses the app container when signing allows it; otherwise the
/// user picks an iCloud Drive folder. Google Drive is a Files folder pick.
enum FolderBackup {
    enum Destination: String, CaseIterable {
        case icloud
        case drive

        var title: String {
            switch self {
            case .icloud: return "iCloud"
            case .drive: return "Google Drive"
            }
        }
    }

    struct Result {
        let ok: Bool
        let uploaded: Int
        let message: String?
    }

    static func migrateLegacyFolder(_ prefs: AppPrefs = .shared) {
        guard prefs.driveFolderBookmark == nil, let legacy = prefs.backupFolderBookmark else { return }
        prefs.driveFolderBookmark = legacy
        if prefs.backupEnabled {
            prefs.driveBackupEnabled = true
        }
    }

    static func hasFolder(_ prefs: AppPrefs = .shared) -> Bool {
        migrateLegacyFolder(prefs)
        return Destination.allCases.contains { resolveFolderURL($0, prefs) != nil }
    }

    static func folderSummary(_ prefs: AppPrefs = .shared) -> String? {
        let names = Destination.allCases.compactMap { destination -> String? in
            guard isEnabled(destination, prefs), let url = resolveFolderURL(destination, prefs) else { return nil }
            defer { url.stopAccessingSecurityScopedResource() }
            return "\(destination.title): \(url.lastPathComponent)"
        }
        return names.isEmpty ? nil : names.joined(separator: "\n")
    }

    static func isEnabled(_ destination: Destination, _ prefs: AppPrefs = .shared) -> Bool {
        switch destination {
        case .icloud: return prefs.icloudBackupEnabled
        case .drive: return prefs.driveBackupEnabled
        }
    }

    static func setEnabled(_ destination: Destination, _ enabled: Bool, prefs: AppPrefs = .shared) {
        switch destination {
        case .icloud: prefs.icloudBackupEnabled = enabled
        case .drive: prefs.driveBackupEnabled = enabled
        }
        prefs.backupEnabled = prefs.icloudBackupEnabled || prefs.driveBackupEnabled
    }

    static func hasDestination(_ destination: Destination, prefs: AppPrefs = .shared) -> Bool {
        resolveFolderURL(destination, prefs) != nil
    }

    /// Persist a security-scoped bookmark for the picked directory.
    static func takeFolder(_ url: URL, destination: Destination = .drive, prefs: AppPrefs = .shared) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(
            options: .minimalBookmark,
            includingResourceValuesForKeys: nil,
            relativeTo: nil,
        )
        switch destination {
        case .icloud:
            prefs.icloudFolderBookmark = data
            prefs.icloudInitialBackupDone = false
        case .drive:
            prefs.driveFolderBookmark = data
            prefs.backupFolderBookmark = data
            prefs.initialBackupDone = false
        }
    }

    static func clearFolder(prefs: AppPrefs = .shared) {
        clearFolder(.drive, prefs: prefs)
        clearFolder(.icloud, prefs: prefs)
        prefs.backupFolderBookmark = nil
        prefs.backupEnabled = false
    }

    static func clearFolder(_ destination: Destination, prefs: AppPrefs = .shared) {
        switch destination {
        case .icloud:
            prefs.icloudFolderBookmark = nil
            prefs.icloudBackupEnabled = false
            prefs.icloudInitialBackupDone = false
        case .drive:
            prefs.driveFolderBookmark = nil
            prefs.backupFolderBookmark = nil
            prefs.driveBackupEnabled = false
            prefs.initialBackupDone = false
            prefs.lastBackupDay = nil
        }
        prefs.backupEnabled = prefs.icloudBackupEnabled || prefs.driveBackupEnabled
    }

    static func maybeRunDaily(prefs: AppPrefs = .shared, onDone: (() -> Void)? = nil) {
        migrateLegacyFolder(prefs)
        let today = LocalDay.today().iso
        let due = Destination.allCases.contains { destination in
            isEnabled(destination, prefs) &&
                hasDestination(destination, prefs: prefs) &&
                lastBackupDay(destination, prefs) != today
        }
        guard due else {
            onDone?()
            return
        }
        DispatchQueue.global(qos: .utility).async {
            _ = run(fullScan: false, prefs: prefs)
            DispatchQueue.main.async { onDone?() }
        }
    }

    static func runNow(prefs: AppPrefs = .shared, onDone: @escaping (Result) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let result = run(fullScan: true, prefs: prefs)
            DispatchQueue.main.async { onDone(result) }
        }
    }

    /// Restore day GPX/JSON files that exist in an enabled backup folder but not locally.
    static func scanRestoreCandidates(prefs: AppPrefs = .shared) -> [DayRestore.Candidate] {
        migrateLegacyFolder(prefs)
        var urls: [URL] = []
        for destination in Destination.allCases where isEnabled(destination, prefs) || hasDestination(destination, prefs: prefs) {
            guard let folder = resolveFolderURL(destination, prefs) else { continue }
            defer { folder.stopAccessingSecurityScopedResource() }
            let listed = (try? FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: nil,
            )) ?? []
            urls.append(contentsOf: listed.filter {
                let name = $0.lastPathComponent
                return name.hasSuffix(".gpx") || name.hasSuffix(".json")
            })
        }
        return DayRestore.candidates(fromFileURLs: urls)
    }

    @discardableResult
    private static func run(fullScan: Bool, prefs: AppPrefs) -> Result {
        migrateLegacyFolder(prefs)
        var uploaded = 0
        var failures: [String] = []
        var wroteAny = false
        for destination in Destination.allCases where isEnabled(destination, prefs) {
            let scanAll = fullScan || !initialDone(destination, prefs)
            let result = backup(destination, fullScan: scanAll, prefs: prefs)
            uploaded += result.uploaded
            if result.ok {
                wroteAny = true
                setLastBackupDay(destination, LocalDay.today().iso, prefs)
                if scanAll { setInitialDone(destination, prefs) }
            } else if let message = result.message {
                failures.append("\(destination.title): \(message)")
            }
        }
        if !wroteAny && failures.isEmpty {
            return Result(ok: false, uploaded: 0, message: "Yedek klasörü yok")
        }
        if failures.isEmpty {
            return Result(ok: true, uploaded: uploaded, message: nil)
        }
        return Result(ok: wroteAny, uploaded: uploaded, message: failures.joined(separator: " · "))
    }

    private static func backup(_ destination: Destination, fullScan: Bool, prefs: AppPrefs) -> Result {
        guard let folder = resolveFolderURL(destination, prefs) else {
            return Result(ok: false, uploaded: 0, message: "Yedek klasörü yok")
        }
        defer { folder.stopAccessingSecurityScopedResource() }

        let store = DayStore.shared
        let dates = fullScan ? store.listDates() : [LocalDay.today().iso]
        var uploaded = 0
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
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
            return Result(ok: true, uploaded: uploaded, message: nil)
        } catch {
            return Result(ok: false, uploaded: uploaded, message: error.localizedDescription)
        }
    }

    /// App iCloud container when the signed build has iCloud Documents.
    /// Sideload builds usually cannot open it; the picked folder is the fallback.
    static func icloudContainerFolder() -> URL? {
        guard let root = FileManager.default.url(forUbiquityContainerIdentifier: nil) else { return nil }
        let folder = root.appendingPathComponent("Documents/DayAtlas", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func resolveFolderURL(_ destination: Destination, _ prefs: AppPrefs) -> URL? {
        if destination == .icloud, prefs.icloudFolderBookmark == nil, let container = icloudContainerFolder() {
            return container
        }
        let data: Data?
        switch destination {
        case .icloud: data = prefs.icloudFolderBookmark
        case .drive: data = prefs.driveFolderBookmark ?? prefs.backupFolderBookmark
        }
        guard let data else { return nil }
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
                switch destination {
                case .icloud: prefs.icloudFolderBookmark = refreshed
                case .drive:
                    prefs.driveFolderBookmark = refreshed
                    prefs.backupFolderBookmark = refreshed
                }
            }
        }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }

    private static func lastBackupDay(_ destination: Destination, _ prefs: AppPrefs) -> String? {
        destination == .icloud ? prefs.lastICloudBackupDay : prefs.lastBackupDay
    }

    private static func setLastBackupDay(_ destination: Destination, _ day: String, _ prefs: AppPrefs) {
        if destination == .icloud {
            prefs.lastICloudBackupDay = day
        } else {
            prefs.lastBackupDay = day
        }
    }

    private static func initialDone(_ destination: Destination, _ prefs: AppPrefs) -> Bool {
        destination == .icloud ? prefs.icloudInitialBackupDone : prefs.initialBackupDone
    }

    private static func setInitialDone(_ destination: Destination, _ prefs: AppPrefs) {
        if destination == .icloud {
            prefs.icloudInitialBackupDone = true
        } else {
            prefs.initialBackupDone = true
        }
    }
}
