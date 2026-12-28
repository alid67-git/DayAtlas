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
    /// Far fixes waiting for three to agree. Not drawn. See RelocationConfirm.
    let relocationHold: [TrackPoint]
    /// Soft-departure fix waiting for the next sample. Survives process death.
    let spikePending: TrackPoint?

    var checkCount: Int { max(gpsCheckCount, points.count) }

    init(
        date: String,
        title: String,
        points: [TrackPoint],
        distanceMeters: Double,
        note: String?,
        photos: [String],
        gpsCheckCount: Int,
        dwellNotes: [Int64: String],
        dwellPhotos: [Int64: String],
        relocationHold: [TrackPoint] = [],
        spikePending: TrackPoint? = nil,
    ) {
        self.date = date
        self.title = title
        self.points = points
        self.distanceMeters = distanceMeters
        self.note = note
        self.photos = photos
        self.gpsCheckCount = gpsCheckCount
        self.dwellNotes = dwellNotes
        self.dwellPhotos = dwellPhotos
        self.relocationHold = relocationHold
        self.spikePending = spikePending
    }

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
