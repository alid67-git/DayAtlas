import Foundation

struct TrackPoint: Equatable {
    /// First time this pin was seen (arrival).
    let timeMillis: Int64
    let lat: Double
    let lon: Double
    let acc: Double?
    /// Last same-place GPS refresh; equals timeMillis until the pin is refreshed in place.
    let lastTimeMillis: Int64
    /// Opened a new place after three agreeing far fixes. Not a one-shot teleport.
    let confirmedPlace: Bool

    init(
        timeMillis: Int64,
        lat: Double,
        lon: Double,
        acc: Double?,
        lastTimeMillis: Int64? = nil,
        confirmedPlace: Bool = false,
    ) {
        self.timeMillis = timeMillis
        self.lat = lat
        self.lon = lon
        self.acc = acc
        self.lastTimeMillis = lastTimeMillis ?? timeMillis
        self.confirmedPlace = confirmedPlace
    }

    func markingConfirmedPlace() -> TrackPoint {
        TrackPoint(
            timeMillis: timeMillis,
            lat: lat,
            lon: lon,
            acc: acc,
            lastTimeMillis: lastTimeMillis,
            confirmedPlace: true,
        )
    }
}
