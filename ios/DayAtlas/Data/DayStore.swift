import CoreLocation
import Foundation

/// Mirrors app/.../DayStore.kt: one JSON + GPX per local calendar day under Documents/days/.
final class DayStore {
    static let shared = DayStore()

    private let lock = NSLock()
    private let fileManager = FileManager.default
    /// Soft-spike hold (Android DayStore pendingPoint).
    private var pendingPoint: TrackPoint?
    private var pendingDateIso: String?

    var daysDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("days", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func jsonURL(for dateIso: String) -> URL {
        daysDirectory.appendingPathComponent("\(dateIso).json")
    }

    func gpxURL(for dateIso: String) -> URL {
        daysDirectory.appendingPathComponent("\(dateIso).gpx")
    }

    /// Removes one calendar day: track files and that day's photos.
    func deleteDay(_ dateIso: String) {
        lock.lock()
        defer { lock.unlock() }
        try? fileManager.removeItem(at: jsonURL(for: dateIso))
        try? fileManager.removeItem(at: gpxURL(for: dateIso))
        let photos = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("photos/\(dateIso)", isDirectory: true)
        try? fileManager.removeItem(at: photos)
    }

    func load(_ dateIso: String) -> DayRecord? {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked(dateIso)
    }

    func loadOrEmpty(_ dateIso: String, timeZone: TimeZone = .current) -> DayRecord {
        if let existing = load(dateIso) { return existing }
        let day = LocalDay.from(iso: dateIso) ?? LocalDay.today(timeZone: timeZone)
        return DayRecord.empty(dateIso: dateIso, title: DayTitle.format(day))
    }

    func loadToday(timeZone: TimeZone = .current) -> DayRecord {
        let day = LocalDay.today(timeZone: timeZone)
        return loadOrEmpty(day.iso, timeZone: timeZone)
    }

    /// ISO dates that have a JSON day file, ascending.
    func listDates() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        let urls = (try? fileManager.contentsOfDirectory(
            at: daysDirectory,
            includingPropertiesForKeys: nil,
        )) ?? []
        return urls
            .map(\.lastPathComponent)
            .compactMap { name -> String? in
                guard name.hasSuffix(".json") else { return nil }
                let iso = String(name.dropLast(5))
                return LocalDay.from(iso: iso) != nil ? iso : nil
            }
            .sorted()
    }

    /// Overwrites a calendar day (restore / import). Writes both JSON and GPX.
    func replaceDay(_ record: DayRecord) {
        lock.lock()
        defer { lock.unlock() }
        let distance = Geo.pathLengthMeters(record.points)
        let normalized = DayRecord(
            date: record.date,
            title: record.title.isEmpty ? record.date : record.title,
            points: record.points,
            distanceMeters: distance,
            note: record.note,
            photos: record.photos,
            gpsCheckCount: max(record.gpsCheckCount, record.points.count),
            dwellNotes: record.dwellNotes,
            dwellPhotos: record.dwellPhotos,
            relocationHold: record.relocationHold,
        )
        persistUnlocked(normalized)
    }

    func updateNote(dateIso: String, note: String?) {
        mutate(dateIso) { record in
            let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
            return DayRecord(
                date: record.date,
                title: record.title,
                points: record.points,
                distanceMeters: record.distanceMeters,
                note: (trimmed?.isEmpty == false) ? String(trimmed!.prefix(500)) : nil,
                photos: record.photos,
                gpsCheckCount: record.gpsCheckCount,
                dwellNotes: record.dwellNotes,
                dwellPhotos: record.dwellPhotos,
                relocationHold: record.relocationHold,
            )
        }
    }

    func setPhotos(dateIso: String, photos: [String]) {
        mutate(dateIso) { record in
            DayRecord(
                date: record.date,
                title: record.title,
                points: record.points,
                distanceMeters: record.distanceMeters,
                note: record.note,
                photos: Array(photos.prefix(PhotoStore.maxPhotosPerDay)),
                gpsCheckCount: record.gpsCheckCount,
                dwellNotes: record.dwellNotes,
                dwellPhotos: record.dwellPhotos,
                relocationHold: record.relocationHold,
            )
        }
    }

    func setDwellNote(dateIso: String, key: Int64, note: String?) {
        mutate(dateIso) { record in
            var notes = record.dwellNotes
            let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let trimmed, !trimmed.isEmpty {
                notes[key] = String(trimmed.prefix(500))
            } else {
                notes.removeValue(forKey: key)
            }
            return DayRecord(
                date: record.date,
                title: record.title,
                points: record.points,
                distanceMeters: record.distanceMeters,
                note: record.note,
                photos: record.photos,
                gpsCheckCount: record.gpsCheckCount,
                dwellNotes: notes,
                dwellPhotos: record.dwellPhotos,
                relocationHold: record.relocationHold,
            )
        }
    }

    func setDwellPhoto(dateIso: String, key: Int64, fileName: String?) {
        mutate(dateIso) { record in
            var photos = record.dwellPhotos
            if let fileName, !fileName.isEmpty {
                photos[key] = fileName
            } else {
                photos.removeValue(forKey: key)
            }
            return DayRecord(
                date: record.date,
                title: record.title,
                points: record.points,
                distanceMeters: record.distanceMeters,
                note: record.note,
                photos: record.photos,
                gpsCheckCount: record.gpsCheckCount,
                dwellNotes: record.dwellNotes,
                dwellPhotos: photos,
                relocationHold: record.relocationHold,
            )
        }
    }

    private func mutate(_ dateIso: String, _ body: (DayRecord) -> DayRecord) {
        lock.lock()
        defer { lock.unlock() }
        let base = loadUnlocked(dateIso) ?? DayRecord.empty(
            dateIso: dateIso,
            title: DayTitle.format(LocalDay.from(iso: dateIso) ?? LocalDay.today()),
        )
        persistUnlocked(body(base))
    }

    @discardableResult
    func append(location: CLLocation, timeZone: TimeZone = .current) -> DayRecord {
        lock.lock()
        defer { lock.unlock() }
        // Prefer wall clock for the calendar day (Android SampleDayBucket idea);
        // GPS timestamp still stamps the point.
        let wall = Date()
        let timeMillis = Int64((location.timestamp.timeIntervalSince1970 * 1000).rounded())
        let day = LocalDay.from(date: wall, timeZone: timeZone)
        let iso = day.iso
        if pendingDateIso != nil, pendingDateIso != iso {
            pendingPoint = nil
            pendingDateIso = nil
        }
        var existing = loadUnlocked(iso)
            ?? DayRecord.empty(dateIso: iso, title: DayTitle.format(day))
        let point = TrackPoint(
            timeMillis: timeMillis,
            lat: location.coordinate.latitude,
            lon: location.coordinate.longitude,
            acc: location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil,
        )
        var pending = (pendingDateIso == iso) ? pendingPoint : nil
        if pending == nil, let saved = existing.spikePending {
            pending = saved
            pendingPoint = saved
            pendingDateIso = iso
        }
        let lastCommitted = existing.points.last

        if let relocation = RelocationConfirm.decide(
            lastCommitted: lastCommitted,
            cluster: existing.relocationHold,
            candidate: point,
        ) {
            switch relocation {
            case .hold(let cluster):
                pendingPoint = nil
                pendingDateIso = nil
                let updated = copy(
                    existing,
                    gpsCheckCount: existing.checkCount + 1,
                    relocationHold: cluster,
                    spikePending: nil,
                    replaceSpikePending: true,
                )
                persistUnlocked(updated)
                return updated
            case .commit(let cluster):
                pendingPoint = nil
                pendingDateIso = nil
                return commitRelocation(existing, cluster)
            case .resume:
                if !existing.relocationHold.isEmpty {
                    existing = copy(existing, relocationHold: [])
                    persistUnlocked(existing)
                }
            }
        }

        if let pending, let lastCommitted {
            switch SpikeConfirm.decide(
                lastCommitted: lastCommitted,
                pending: pending,
                candidate: point,
            ) {
            case .dropPending(let candidate):
                pendingPoint = nil
                pendingDateIso = nil
                existing = copy(existing, spikePending: nil, replaceSpikePending: true)
                persistUnlocked(existing)
                if !JumpFilter.shouldAccept(existing: existing.points, candidate: candidate) {
                    return existing
                }
                return commitCandidateUnlocked(existing, candidate)
            case .commitPendingThen(let held, let candidate):
                pendingPoint = nil
                pendingDateIso = nil
                existing = commitGeometryUnlocked(existing, held)
                if !JumpFilter.shouldAccept(existing: existing.points, candidate: candidate) {
                    return existing
                }
                return commitCandidateUnlocked(existing, candidate)
            case .hold(let nextPending):
                pendingPoint = nextPending
                pendingDateIso = iso
                let updated = withCheckBump(existing, spikePending: nextPending)
                persistUnlocked(updated)
                return updated
            case .process:
                break
            }
        }

        if !JumpFilter.shouldAccept(existing: existing.points, candidate: point) {
            return existing
        }

        switch SpikeConfirm.decide(
            lastCommitted: existing.points.last,
            pending: nil,
            candidate: point,
        ) {
        case .hold(let held):
            pendingPoint = held
            pendingDateIso = iso
            let updated = withCheckBump(existing, spikePending: held)
            persistUnlocked(updated)
            return updated
        case .process(let candidate):
            return commitCandidateUnlocked(existing, candidate)
        default:
            return commitCandidateUnlocked(existing, point)
        }
    }

    @discardableResult
    func removePointAt(dateIso: String, index: Int) -> DayRecord? {
        lock.lock()
        defer { lock.unlock() }
        guard var existing = loadUnlocked(dateIso),
              existing.points.indices.contains(index) else {
            return nil
        }
        existing = DayRecord(
            date: existing.date,
            title: existing.title,
            points: {
                var pts = existing.points
                pts.remove(at: index)
                return pts
            }(),
            distanceMeters: 0,
            note: existing.note,
            photos: existing.photos,
            gpsCheckCount: existing.gpsCheckCount,
            dwellNotes: existing.dwellNotes,
            dwellPhotos: existing.dwellPhotos,
            relocationHold: existing.relocationHold,
        )
        if existing.points.isEmpty,
           (existing.note == nil || existing.note?.isEmpty == true),
           existing.photos.isEmpty,
           existing.dwellNotes.isEmpty,
           existing.dwellPhotos.isEmpty {
            try? fileManager.removeItem(at: jsonURL(for: dateIso))
            try? fileManager.removeItem(at: gpxURL(for: dateIso))
            return DayRecord.empty(dateIso: dateIso, title: existing.title)
        }
        let updated = DayRecord(
            date: existing.date,
            title: existing.title,
            points: existing.points,
            distanceMeters: Geo.pathLengthMeters(existing.points),
            note: existing.note,
            photos: existing.photos,
            gpsCheckCount: existing.gpsCheckCount,
            dwellNotes: existing.dwellNotes,
            dwellPhotos: existing.dwellPhotos,
            relocationHold: existing.relocationHold,
        )
        persistUnlocked(updated)
        return updated
    }

    /// Persist TrackHeal display cleanup into the day file (user-initiated).
    @discardableResult
    func applyTrackHeal(dateIso: String) -> DayRecord? {
        guard let existing = load(dateIso) else { return nil }
        let healed = TrackHeal.withoutReconnectTeleports(existing.points)
        guard healed.count != existing.points.count || healed != existing.points else {
            return existing
        }
        let updated = DayRecord(
            date: existing.date,
            title: existing.title,
            points: healed,
            distanceMeters: Geo.pathLengthMeters(healed),
            note: existing.note,
            photos: existing.photos,
            gpsCheckCount: existing.gpsCheckCount,
            dwellNotes: existing.dwellNotes,
            dwellPhotos: existing.dwellPhotos,
            relocationHold: existing.relocationHold,
        )
        replaceDay(updated)
        return updated
    }

    private func withCheckBump(_ record: DayRecord, spikePending: TrackPoint?) -> DayRecord {
        DayRecord(
            date: record.date,
            title: record.title,
            points: record.points,
            distanceMeters: record.distanceMeters,
            note: record.note,
            photos: record.photos,
            gpsCheckCount: max(record.gpsCheckCount, record.points.count) + 1,
            dwellNotes: record.dwellNotes,
            dwellPhotos: record.dwellPhotos,
            relocationHold: record.relocationHold,
            spikePending: spikePending,
        )
    }

    /// Earlier held fixes were already counted. Only the confirming fix bumps GPS.
    private func commitRelocation(_ existing: DayRecord, _ cluster: [TrackPoint]) -> DayRecord {
        var rec = copy(existing, relocationHold: [], spikePending: nil, replaceSpikePending: true)
        for (index, raw) in cluster.enumerated() {
            let point = index == 0 ? raw.markingConfirmedPlace() : raw
            let bump = index == cluster.count - 1 ? 1 : 0
            rec = commitCandidateUnlocked(rec, point, checkBump: bump)
        }
        return rec
    }

    private func commitCandidateUnlocked(
        _ existing: DayRecord,
        _ point: TrackPoint,
        checkBump: Int = 1,
    ) -> DayRecord {
        let nextChecks = max(existing.gpsCheckCount, existing.points.count) + checkBump
        if let last = existing.points.last {
            let drift = Geo.haversineMeters(last.lat, last.lon, point.lat, point.lon)
            if drift < Geo.samePlaceRadiusM {
                let refreshed = TrackPoint(
                    timeMillis: last.timeMillis,
                    lat: last.lat,
                    lon: last.lon,
                    acc: point.acc ?? last.acc,
                    lastTimeMillis: max(point.timeMillis, last.lastTimeMillis),
                    confirmedPlace: last.confirmedPlace,
                )
                var points = existing.points
                points[points.count - 1] = refreshed
                let updated = DayRecord(
                    date: existing.date,
                    title: existing.title,
                    points: points,
                    distanceMeters: Geo.pathLengthMeters(points),
                    note: existing.note,
                    photos: existing.photos,
                    gpsCheckCount: nextChecks,
                    dwellNotes: existing.dwellNotes,
                    dwellPhotos: existing.dwellPhotos,
                    relocationHold: existing.relocationHold,
                    spikePending: nil,
                )
                persistUnlocked(updated)
                return updated
            }
        }
        return commitGeometryUnlocked(existing, point, nextChecks)
    }

    private func commitGeometryUnlocked(
        _ existing: DayRecord,
        _ point: TrackPoint,
        _ gpsChecks: Int? = nil,
    ) -> DayRecord {
        var points = existing.points
        points.append(point)
        let updated = DayRecord(
            date: existing.date,
            title: existing.title,
            points: points,
            distanceMeters: Geo.pathLengthMeters(points),
            note: existing.note,
            photos: existing.photos,
            gpsCheckCount: gpsChecks ?? (max(existing.gpsCheckCount, existing.points.count) + 1),
            dwellNotes: existing.dwellNotes,
            dwellPhotos: existing.dwellPhotos,
            relocationHold: existing.relocationHold,
            spikePending: nil,
        )
        persistUnlocked(updated)
        return updated
    }

    private func copy(
        _ record: DayRecord,
        gpsCheckCount: Int? = nil,
        relocationHold: [TrackPoint]? = nil,
        spikePending: TrackPoint? = nil,
        replaceSpikePending: Bool = false,
    ) -> DayRecord {
        DayRecord(
            date: record.date,
            title: record.title,
            points: record.points,
            distanceMeters: record.distanceMeters,
            note: record.note,
            photos: record.photos,
            gpsCheckCount: gpsCheckCount ?? record.gpsCheckCount,
            dwellNotes: record.dwellNotes,
            dwellPhotos: record.dwellPhotos,
            relocationHold: relocationHold ?? record.relocationHold,
            spikePending: replaceSpikePending ? spikePending : record.spikePending,
        )
    }

    private func loadUnlocked(_ dateIso: String) -> DayRecord? {
        guard let data = try? Data(contentsOf: jsonURL(for: dateIso)) else { return nil }
        return try? DayJson.fromJson(data)
    }

    private func persistUnlocked(_ record: DayRecord) {
        _ = daysDirectory
        DayJson.writeAtomic(DayJson.toJson(record), to: jsonURL(for: record.date))
        DayJson.writeAtomic(DayJson.toGpx(record), to: gpxURL(for: record.date))
    }
}
