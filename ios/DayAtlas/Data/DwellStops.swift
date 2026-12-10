import Foundation

/// Mirrors Android DwellStops.kt — places stayed ≥15 minutes within ~80 m.
enum DwellStops {
    static let minDwellMillis: Int64 = 15 * 60_000

    struct Stop: Equatable, Hashable, Identifiable {
        let startIndex: Int
        let endIndex: Int
        let startMillis: Int64
        let endMillis: Int64
        let lat: Double
        let lon: Double

        var id: Int64 { startMillis }
        var durationMillis: Int64 { max(0, endMillis - startMillis) }
        var noteKey: Int64 { startMillis }

        func hash(into hasher: inout Hasher) {
            hasher.combine(startMillis)
        }

        func isActive(in record: DayRecord?) -> Bool {
            guard let record else { return false }
            let note = record.dwellNotes[noteKey]
            let photo = record.dwellPhotos[noteKey]
            return (note?.isEmpty == false) || (photo?.isEmpty == false)
        }
    }

    static func find(
        points: [TrackPoint],
        minDwellMillis: Int64 = minDwellMillis,
        radiusMeters: Double = Geo.samePlaceRadiusM,
    ) -> [Stop] {
        guard !points.isEmpty else { return [] }
        var out: [Stop] = []
        var clusterStart = 0
        var sumLat = points[0].lat
        var sumLon = points[0].lon
        var count = 1

        func flush(endExclusive: Int) {
            guard endExclusive > clusterStart else { return }
            let first = points[clusterStart]
            let last = points[endExclusive - 1]
            let start = first.timeMillis
            let end = max(last.lastTimeMillis, last.timeMillis)
            if end - start < minDwellMillis { return }
            out.append(
                Stop(
                    startIndex: clusterStart,
                    endIndex: endExclusive - 1,
                    startMillis: start,
                    endMillis: end,
                    lat: sumLat / Double(count),
                    lon: sumLon / Double(count),
                ),
            )
        }

        for i in 1..<points.count {
            let anchor = points[clusterStart]
            let cur = points[i]
            let dist = Geo.haversineMeters(anchor.lat, anchor.lon, cur.lat, cur.lon)
            if dist <= radiusMeters {
                sumLat += cur.lat
                sumLon += cur.lon
                count += 1
                continue
            }
            flush(endExclusive: i)
            clusterStart = i
            sumLat = cur.lat
            sumLon = cur.lon
            count = 1
        }
        flush(endExclusive: points.count)
        return out
    }
}
