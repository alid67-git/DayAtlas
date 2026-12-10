import Foundation

struct DayRecord: Equatable {
    let date: String
    let title: String
    let points: [TrackPoint]
    let distanceMeters: Double
    let note: String?
    let photos: [String]
    let gpsCheckCount: Int
    let dwellNotes: [Int64: String]
    let dwellPhotos: [Int64: String]

    var checkCount: Int { max(gpsCheckCount, points.count) }

    static func empty(dateIso: String, title: String) -> DayRecord {
        DayRecord(
            date: dateIso,
            title: title,
            points: [],
            distanceMeters: 0,
            note: nil,
            photos: [],
            gpsCheckCount: 0,
            dwellNotes: [:],
            dwellPhotos: [:],
        )
    }
}
