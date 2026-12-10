import CoreLocation
import Foundation

/// Mirrors app/.../DayStore.kt: one JSON + GPX per local calendar day under Documents/days/.
final class DayStore {
    static let shared = DayStore()

    private let lock = NSLock()
    private let fileManager = FileManager.default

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
        let timeMillis = Int64((location.timestamp.timeIntervalSince1970 * 1000).rounded())
        let day = LocalDay.from(date: location.timestamp, timeZone: timeZone)
        let existing = loadUnlocked(day.iso)
            ?? DayRecord.empty(dateIso: day.iso, title: DayTitle.format(day))
        let candidate = TrackPoint(
            timeMillis: timeMillis,
            lat: location.coordinate.latitude,
            lon: location.coordinate.longitude,
            acc: location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil,
        )

        var points = existing.points
        var gpsChecks = max(existing.gpsCheckCount, points.count) + 1

        if let last = points.last {
            let drift = Geo.haversineMeters(last.lat, last.lon, candidate.lat, candidate.lon)
            if drift < Geo.samePlaceRadiusM {
                // Same-place refresh: keep pin, bump lastTimeMillis.
                let refreshed = TrackPoint(
                    timeMillis: last.timeMillis,
                    lat: last.lat,
                    lon: last.lon,
                    acc: candidate.acc ?? last.acc,
                    lastTimeMillis: timeMillis,
                )
                points[points.count - 1] = refreshed
            } else if JumpFilter.shouldAccept(existing: points, candidate: candidate) {
                points.append(candidate)
            } else {
                // Reject teleport; still count the GPS check.
                let updated = DayRecord(
                    date: existing.date,
                    title: existing.title,
                    points: points,
                    distanceMeters: Geo.pathLengthMeters(points),
                    note: existing.note,
                    photos: existing.photos,
                    gpsCheckCount: gpsChecks,
                    dwellNotes: existing.dwellNotes,
                    dwellPhotos: existing.dwellPhotos,
                )
                persistUnlocked(updated)
                return updated
            }
        } else {
            points.append(candidate)
        }

        let updated = DayRecord(
            date: existing.date,
            title: existing.title,
            points: points,
            distanceMeters: Geo.pathLengthMeters(points),
            note: existing.note,
            photos: existing.photos,
            gpsCheckCount: gpsChecks,
            dwellNotes: existing.dwellNotes,
            dwellPhotos: existing.dwellPhotos,
        )
        persistUnlocked(updated)
        return updated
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
