import Foundation

enum DayJsonError: Error {
    case invalid
}

/// JSON/GPX shape matches Android DayJson.kt (same keys under files/days/).
enum DayJson {
    static func toJson(_ record: DayRecord) -> String {
        var pointsArr: [[String: Any]] = []
        pointsArr.reserveCapacity(record.points.count)
        for p in record.points {
            var o: [String: Any] = [
                "t": p.timeMillis,
                "lat": p.lat,
                "lon": p.lon,
            ]
            if let acc = p.acc {
                o["acc"] = acc
            }
            if p.lastTimeMillis != p.timeMillis {
                o["lastTimeMillis"] = p.lastTimeMillis
            }
            if p.confirmedPlace {
                o["cp"] = true
            }
            pointsArr.append(o)
        }
        var root: [String: Any] = [
            "version": 1,
            "date": record.date,
            "title": record.title,
            "distanceMeters": record.distanceMeters,
            "points": pointsArr,
            "gpsCheckCount": record.gpsCheckCount,
            "photos": record.photos,
        ]
        if let note = record.note, !note.isEmpty {
            root["note"] = note
        }
        if !record.dwellNotes.isEmpty {
            var map: [String: String] = [:]
            for (k, v) in record.dwellNotes { map[String(k)] = v }
            root["dwellNotes"] = map
        }
        if !record.dwellPhotos.isEmpty {
            var map: [String: String] = [:]
            for (k, v) in record.dwellPhotos { map[String(k)] = v }
            root["dwellPhotos"] = map
        }
        if !record.relocationHold.isEmpty {
            root["relocationHold"] = record.relocationHold.map { pointJson($0) }
        }
        if let pending = record.spikePending {
            root["spikePending"] = pointJson(pending)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    static func fromJson(_ data: Data) throws -> DayRecord {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let date = root["date"] as? String else {
            throw DayJsonError.invalid
        }
        let title = (root["title"] as? String) ?? date
        let points = parsePoints(root["points"])
        let relocationHold = parsePoints(root["relocationHold"])
        let spikePending = (root["spikePending"] as? [String: Any]).flatMap { parsePoints([$0]).first }
        let distance = double(root["distanceMeters"]) ?? Geo.pathLengthMeters(points)
        let note = (root["note"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = (root["photos"] as? [String]) ?? []
        let gpsCheck = int(root["gpsCheckCount"]) ?? points.count
        let dwellNotes = stringKeyedLongMap(root["dwellNotes"])
        let dwellPhotos = stringKeyedLongMap(root["dwellPhotos"])
        return DayRecord(
            date: date,
            title: title,
            points: points,
            distanceMeters: distance,
            note: (note?.isEmpty == false) ? note : nil,
            photos: photos,
            gpsCheckCount: gpsCheck,
            dwellNotes: dwellNotes,
            dwellPhotos: dwellPhotos,
            relocationHold: relocationHold,
            spikePending: spikePending,
        )
    }

    private static func pointJson(_ p: TrackPoint) -> [String: Any] {
        var o: [String: Any] = [
            "t": p.timeMillis,
            "lat": p.lat,
            "lon": p.lon,
        ]
        if let acc = p.acc {
            o["acc"] = acc
        }
        if p.lastTimeMillis != p.timeMillis {
            o["lastTimeMillis"] = p.lastTimeMillis
        }
        if p.confirmedPlace {
            o["cp"] = true
        }
        return o
    }

    private static func parsePoints(_ raw: Any?) -> [TrackPoint] {
        let pointsArr = (raw as? [[String: Any]]) ?? []
        return pointsArr.compactMap { o in
            guard let t = int64(o["t"]),
                  let lat = double(o["lat"]),
                  let lon = double(o["lon"]) else {
                return nil
            }
            let acc = double(o["acc"])
            let last = int64(o["lastTimeMillis"]) ?? int64(o["lt"])
            let confirmed = (o["cp"] as? Bool) ?? ((o["cp"] as? NSNumber)?.boolValue ?? false)
            return TrackPoint(
                timeMillis: t,
                lat: lat,
                lon: lon,
                acc: acc,
                lastTimeMillis: last,
                confirmedPlace: confirmed,
            )
        }
    }

    /// Parses a DayAtlas (or compatible) GPX track back into a day record.
    /// GPX `<time>` values: `...Z`, numeric offsets, and fractional seconds.
    static func parseGpxTime(_ raw: String) -> Date? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: text) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: text)
    }

    static func fromGpx(dateIso: String, raw: String) -> DayRecord? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(of: "<gpx", options: [.caseInsensitive, .diacriticInsensitive]) != nil else {
            return nil
        }
        let parser = GpxTrackParser()
        guard parser.parse(trimmed) else { return nil }
        let sorted = parser.points.sorted { $0.timeMillis < $1.timeMillis }
        let title = parser.trackName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return DayRecord(
            date: dateIso,
            title: (title?.isEmpty == false) ? title! : dateIso,
            points: sorted,
            distanceMeters: Geo.pathLengthMeters(sorted),
            note: nil,
            photos: [],
            gpsCheckCount: sorted.count,
            dwellNotes: [:],
            dwellPhotos: [:],
        )
    }

    static func toGpx(_ record: DayRecord) -> String {
        let formatter = ISO8601DateFormatter()
        var s = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        s += "<gpx version=\"1.1\" creator=\"DayAtlas\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
        s += "  <trk>\n"
        s += "    <name>\(escapeXml(record.title))</name>\n"
        s += "    <trkseg>\n"
        for p in record.points {
            let date = Date(timeIntervalSince1970: Double(p.timeMillis) / 1000.0)
            s += "      <trkpt lat=\"\(p.lat)\" lon=\"\(p.lon)\">\n"
            s += "        <time>\(formatter.string(from: date))</time>\n"
            if let acc = p.acc {
                s += "        <hdop>\(acc)</hdop>\n"
            }
            s += "      </trkpt>\n"
        }
        s += "    </trkseg>\n"
        s += "  </trk>\n"
        s += "</gpx>\n"
        return s
    }

    static func writeAtomic(_ content: String, to url: URL) {
        let tmp = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".tmp")
        do {
            try content.write(to: tmp, atomically: false, encoding: .utf8)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            try FileManager.default.moveItem(at: tmp, to: url)
        } catch {
            try? FileManager.default.removeItem(at: tmp)
        }
    }

    private static func escapeXml(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func double(_ any: Any?) -> Double? {
        (any as? NSNumber)?.doubleValue
    }

    private static func int(_ any: Any?) -> Int? {
        (any as? NSNumber)?.intValue
    }

    private static func int64(_ any: Any?) -> Int64? {
        (any as? NSNumber)?.int64Value
    }

    private static func stringKeyedLongMap(_ any: Any?) -> [Int64: String] {
        guard let dict = any as? [String: String] else { return [:] }
        var out: [Int64: String] = [:]
        for (k, v) in dict {
            if let key = Int64(k) { out[key] = v }
        }
        return out
    }
}

// MARK: - GPX parser (kept from prior iOS port)

private final class GpxTrackParser: NSObject, XMLParserDelegate {
    private(set) var points: [TrackPoint] = []
    private(set) var trackName: String?
    private var currentLat: Double?
    private var currentLon: Double?
    private var currentTime: String?
    private var currentHdop: String?
    private var currentElement = ""
    private var inTrkpt = false
    private var inName = false

    func parse(_ raw: String) -> Bool {
        guard let data = raw.data(using: .utf8) else { return false }
        let parser = XMLParser(data: data)
        parser.delegate = self
        return parser.parse()
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:],
    ) {
        currentElement = elementName.lowercased()
        if currentElement == "trkpt" {
            inTrkpt = true
            currentLat = Double(attributeDict["lat"] ?? "")
            currentLon = Double(attributeDict["lon"] ?? "")
            currentTime = nil
            currentHdop = nil
        } else if currentElement == "name" {
            inName = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if inTrkpt {
            if currentElement == "time" { currentTime = (currentTime ?? "") + trimmed }
            if currentElement == "hdop" { currentHdop = (currentHdop ?? "") + trimmed }
        } else if inName {
            trackName = (trackName ?? "") + trimmed
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
    ) {
        let name = elementName.lowercased()
        if name == "trkpt" {
            defer {
                inTrkpt = false
                currentLat = nil
                currentLon = nil
                currentTime = nil
                currentHdop = nil
            }
            guard let lat = currentLat, let lon = currentLon else { return }
            // A missing or unparsed time used to become the point index (0, 1, 2…).
            // One-millisecond gaps made every leg look faster than 120 km/h, so
            // the imported day kept its points and showed 0 km.
            guard let time = currentTime, let date = DayJson.parseGpxTime(time) else { return }
            let millis = Int64((date.timeIntervalSince1970 * 1000).rounded())
            let acc = currentHdop.flatMap(Double.init)
            points.append(TrackPoint(timeMillis: millis, lat: lat, lon: lon, acc: acc))
        } else if name == "name" {
            inName = false
        }
        currentElement = ""
    }
}
