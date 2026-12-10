import Foundation

struct TrackPoint: Equatable {
    /// First time this pin was seen (arrival).
    let timeMillis: Int64
    let lat: Double
    let lon: Double
    let acc: Double?
    /// Last same-place GPS refresh; equals timeMillis until the pin is refreshed in place.
    let lastTimeMillis: Int64

    init(timeMillis: Int64, lat: Double, lon: Double, acc: Double?, lastTimeMillis: Int64? = nil) {
        self.timeMillis = timeMillis
        self.lat = lat
        self.lon = lon
        self.acc = acc
        self.lastTimeMillis = lastTimeMillis ?? timeMillis
    }
}
