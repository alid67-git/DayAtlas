import CoreLocation
import XCTest
@testable import DayAtlas

/// Mirrors app/src/test/java/com/dayatlas/app/data/DayLogicTest.kt so the
/// same expectations are checked on both platforms.
final class GeoTests: XCTestCase {
    func testNearbyPointsHaveExpectedDistance() {
        let meters = Geo.haversineMeters(41.0, 29.0, 41.0, 29.001)
        XCTAssertTrue((70.0...110.0).contains(meters), "expected ~85m, was \(meters)")
    }

    func testPathLengthSumsSegments() {
        let points = [
            TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil),
            TrackPoint(timeMillis: 60_000, lat: 41.0, lon: 29.001, acc: nil),
            TrackPoint(timeMillis: 120_000, lat: 41.0, lon: 29.002, acc: nil),
        ]
        let len = Geo.pathLengthMeters(points)
        XCTAssertTrue((140.0...220.0).contains(len))
    }

    func testFlightHopIsNotDrivenDistance() {
        let kurtkoy = TrackPoint(timeMillis: 0, lat: 40.91, lon: 29.32, acc: nil)
        let ankara = TrackPoint(
            timeMillis: 2 * 3_600_000,
            lat: 40.128,
            lon: 32.995,
            acc: nil,
            confirmedPlace: true,
        )
        XCTAssertTrue(Geo.pathLengthMeters([kurtkoy, ankara]) < 1)
        XCTAssertTrue(JumpFilter.findJumps([kurtkoy, ankara]).isEmpty)
        XCTAssertEqual(2, TrackHeal.withoutReconnectTeleports([kurtkoy, ankara]).count)
    }
}

final class DayTitleTests: XCTestCase {
    func testTurkishTitleUsesLocalCalendarDay() {
        let day = LocalDay(year: 2026, month: 8, day: 28)
        XCTAssertEqual(DayTitle.format(day), "Günlük 28 Ağu 2026")
    }

    func testIsoIsYearMonthDay() {
        let day = LocalDay(year: 2026, month: 8, day: 28)
        XCTAssertEqual(day.iso, "2026-08-28")
    }

    func testFromIsoAndShift() {
        let day = LocalDay.from(iso: "2026-12-10")
        XCTAssertEqual(day?.iso, "2026-12-10")
        XCTAssertEqual(day?.shifting(days: -1).iso, "2026-12-09")
    }
}

final class DayJsonTests: XCTestCase {
    func testRoundTripPreservesPointsAndNote() throws {
        let record = DayRecord(
            date: "2026-08-28",
            title: "Günlük 28 Ağu 2026",
            points: [TrackPoint(timeMillis: 1_000, lat: 41.01, lon: 29.02, acc: 12.5, lastTimeMillis: 1_500)],
            distanceMeters: 0,
            note: "test notu",
            photos: ["a.jpg"],
            gpsCheckCount: 3,
            dwellNotes: [1_000: "durak"],
            dwellPhotos: [:],
        )
        let parsed = try DayJson.fromJson(Data(DayJson.toJson(record).utf8))
        XCTAssertEqual(record.date, parsed.date)
        XCTAssertEqual(record.title, parsed.title)
        XCTAssertEqual(1, parsed.points.count)
        XCTAssertEqual(41.01, parsed.points[0].lat, accuracy: 1e-6)
        XCTAssertEqual(1_500, parsed.points[0].lastTimeMillis)
        XCTAssertEqual("test notu", parsed.note)
        XCTAssertEqual(["a.jpg"], parsed.photos)
        XCTAssertEqual(3, parsed.gpsCheckCount)
        XCTAssertEqual("durak", parsed.dwellNotes[1_000])
        XCTAssertTrue(DayJson.toGpx(record).contains("<trkpt"))
    }

    func testFractionalGpxTimeKeepsDistance() {
        let raw = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
          <trk><trkseg>
            <trkpt lat="41.0000" lon="29.0000"><time>2026-12-19T10:00:00.000Z</time></trkpt>
            <trkpt lat="41.0100" lon="29.0000"><time>2026-12-19T10:02:00.500Z</time></trkpt>
          </trkseg></trk>
        </gpx>
        """
        let parsed = DayJson.fromGpx(dateIso: "2026-12-19", raw: raw)
        XCTAssertEqual(2, parsed?.points.count)
        XCTAssertGreaterThan(parsed?.distanceMeters ?? 0, 500)
    }

    func testFromGpxRoundTrip() {
        let record = DayRecord(
            date: "2026-11-07",
            title: "Günlük 7 Kas 2026",
            points: [
                TrackPoint(timeMillis: 1_699_344_000_000, lat: 7.88, lon: 98.38, acc: 8),
                TrackPoint(timeMillis: 1_699_344_060_000, lat: 7.89, lon: 98.39, acc: nil),
            ],
            distanceMeters: 0,
            note: nil,
            photos: [],
            gpsCheckCount: 2,
            dwellNotes: [:],
            dwellPhotos: [:],
        )
        let gpx = DayJson.toGpx(record)
        let parsed = DayJson.fromGpx(dateIso: "2026-11-07", raw: gpx)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(2, parsed?.points.count)
        XCTAssertEqual(7.88, parsed?.points[0].lat ?? 0, accuracy: 1e-6)
        XCTAssertEqual("2026-11-07", parsed?.date)
    }
}

final class JumpFilterTests: XCTestCase {
    func testAcceptsSlowMove() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let b = TrackPoint(timeMillis: 60_000, lat: 41.001, lon: 29.0, acc: nil)
        XCTAssertTrue(JumpFilter.shouldAccept(existing: [a], candidate: b))
    }

    func testRejectsTeleport() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let b = TrackPoint(timeMillis: 1_000, lat: 42.0, lon: 30.0, acc: nil)
        XCTAssertFalse(JumpFilter.shouldAccept(existing: [a], candidate: b))
    }
}

final class RouteGapsTests: XCTestCase {
    func testBreaksOnLongGap() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let delayed = TrackPoint(timeMillis: 8 * 60_000, lat: 41.04, lon: 29.0, acc: nil)
        XCTAssertFalse(RouteGaps.shouldBreak(previous: a, current: delayed))
        let b = TrackPoint(timeMillis: 20 * 60_000, lat: 41.02, lon: 29.02, acc: nil)
        XCTAssertTrue(RouteGaps.shouldBreak(previous: a, current: b))
        XCTAssertEqual([0, 1], RouteGaps.segmentStarts([a, b]))
    }
}

final class DayRestoreTests: XCTestCase {
    func testDateIsoFromFileName() {
        XCTAssertEqual("2026-11-07", DayRestore.dateIsoFromFileName("2026-11-07.gpx"))
        XCTAssertEqual("2026-11-07", DayRestore.dateIsoFromFileName("/tmp/2026-11-07.json"))
        XCTAssertEqual("2026-10-26", DayRestore.dateIsoFromFileName("RideAtlas_2026-10-26.gpx"))
        XCTAssertNil(DayRestore.dateIsoFromFileName("notes.txt"))
    }
}

final class DwellStopsTests: XCTestCase {
    func testEmptyOrSingleFreshPointYieldsNothing() {
        XCTAssertTrue(DwellStops.find(points: []).isEmpty)
        XCTAssertTrue(DwellStops.find(points: [TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)]).isEmpty)
    }

    func testShortStayIsIgnored() {
        let points = (0...20).map { i in
            TrackPoint(timeMillis: Int64(i) * 30_000, lat: 41.0, lon: 29.0, acc: nil)
        }
        XCTAssertTrue(DwellStops.find(points: points).isEmpty)
    }

    func testFifteenMinuteStayIsDetected() {
        let points = (0...32).map { i in
            TrackPoint(timeMillis: Int64(i) * 30_000, lat: 41.01, lon: 29.02, acc: nil)
        }
        let stops = DwellStops.find(points: points)
        XCTAssertEqual(1, stops.count)
        XCTAssertEqual(0, stops[0].startMillis)
        XCTAssertEqual(32 * 30_000, stops[0].endMillis)
        XCTAssertTrue(stops[0].durationMillis >= DwellStops.minDwellMillis)
    }

    func testCollapsedSamePlacePinWithLastTimeIsDetected() {
        let pin = TrackPoint(
            timeMillis: 0,
            lat: 41.0,
            lon: 29.0,
            acc: nil,
            lastTimeMillis: 20 * 60_000,
        )
        let stops = DwellStops.find(points: [pin])
        XCTAssertEqual(1, stops.count)
        XCTAssertEqual(20 * 60_000, stops[0].durationMillis)
    }

    func testLeavingRadiusStartsNewCluster() {
        let home = (0...40).map { i in
            TrackPoint(timeMillis: Int64(i) * 30_000, lat: 41.0, lon: 29.0, acc: nil)
        }
        let elsewhere = (41...80).map { i in
            TrackPoint(timeMillis: Int64(i) * 30_000, lat: 41.0, lon: 29.002, acc: nil)
        }
        let stops = DwellStops.find(points: home + elsewhere)
        XCTAssertEqual(2, stops.count)
    }
}

final class TrackPointLookupTests: XCTestCase {
    func testNearestWithinRadius() {
        let points = [
            TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil),
            TrackPoint(timeMillis: 1, lat: 41.001, lon: 29.0, acc: nil),
        ]
        let hit = TrackPointLookup.nearest(points: points, lat: 41.0002, lon: 29.0)
        XCTAssertEqual(0, hit?.index)
    }

    func testNearestOutsideRadiusIsNil() {
        let points = [TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)]
        XCTAssertNil(TrackPointLookup.nearest(points: points, lat: 42.0, lon: 30.0))
    }
}

final class JumpFilterFindTests: XCTestCase {
    func testFindJumpsFlagsTeleport() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let b = TrackPoint(timeMillis: 1_000, lat: 42.0, lon: 30.0, acc: nil)
        let jumps = JumpFilter.findJumps([a, b])
        XCTAssertEqual(1, jumps.count)
        XCTAssertEqual(1, jumps[0].index)
    }
}

final class TrackHealTests: XCTestCase {
    func testDropsClassicSpike() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let spike = TrackPoint(timeMillis: 60_000, lat: 41.05, lon: 29.0, acc: nil)
        let c = TrackPoint(timeMillis: 120_000, lat: 41.001, lon: 29.001, acc: nil)
        let healed = TrackHeal.withoutReconnectTeleports([a, spike, c])
        XCTAssertEqual(2, healed.count)
        XCTAssertEqual(a.lat, healed[0].lat, accuracy: 1e-6)
        XCTAssertEqual(c.lat, healed[1].lat, accuracy: 1e-6)
    }
}

final class SpikeConfirmTests: XCTestCase {
    func testSoftDepartureHolds() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let b = TrackPoint(timeMillis: 60_000, lat: 41.002, lon: 29.0, acc: nil)
        let outcome = SpikeConfirm.decide(lastCommitted: a, pending: nil, candidate: b)
        if case .hold = outcome {
            // ok
        } else {
            XCTFail("expected hold, got \(outcome)")
        }
    }

    func testReboundDropsPending() {
        let a = TrackPoint(timeMillis: 0, lat: 41.0, lon: 29.0, acc: nil)
        let pending = TrackPoint(timeMillis: 60_000, lat: 41.002, lon: 29.0, acc: nil)
        let back = TrackPoint(timeMillis: 120_000, lat: 41.0001, lon: 29.0001, acc: nil)
        let outcome = SpikeConfirm.decide(lastCommitted: a, pending: pending, candidate: back)
        if case .dropPending = outcome {
            // ok
        } else {
            XCTFail("expected dropPending, got \(outcome)")
        }
    }
}

final class PromoCodeTests: XCTestCase {
    func testRedeemAcceptsKnownCode() {
        let prefs = AppPrefs.shared
        let before = prefs.promoUnlockExpiresAtMillis
        prefs.promoUnlockExpiresAtMillis = 0
        XCTAssertTrue(PromoCode.redeem("dayatlasdost", prefs: prefs))
        XCTAssertTrue(prefs.promoUnlocked)
        prefs.promoUnlockExpiresAtMillis = before
    }

    func testRedeemRejectsBadCode() {
        XCTAssertFalse(PromoCode.redeem("NOPE"))
    }
}

final class StationaryBackoffTests: XCTestCase {
    func testMotionDropsToFloor() {
        let base = 180
        var state = StationaryBackoff.reset(userBaseSeconds: base)
        state = StationaryBackoff.onSample(
            lat: 41.0, lon: 29.0, userBaseSeconds: base, state: state,
        )
        // ~200 m east — first off-circle tips to motion floor, keeps anchor.
        state = StationaryBackoff.onSample(
            lat: 41.0, lon: 29.0025, userBaseSeconds: base, state: state,
        )
        XCTAssertEqual(state.effectiveIntervalSeconds, 10)
        XCTAssertEqual(state.movingStreak, 1)
    }

    func testStationaryCoarsensAfterStreak() {
        let base = 10
        var state = StationaryBackoff.State(
            effectiveIntervalSeconds: 10,
            stationaryStreak: 0,
            lastLat: 41.0,
            lastLon: 29.0,
            movingStreak: 0,
        )
        for _ in 0..<3 {
            state = StationaryBackoff.onSample(
                lat: 41.0, lon: 29.0, userBaseSeconds: base, state: state,
            )
        }
        XCTAssertEqual(state.effectiveIntervalSeconds, 20)
    }
}

final class LocationFixPolicyTests: XCTestCase {
    func testFreshFixIsAccepted() {
        let now = Date()
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0),
            altitude: 0,
            horizontalAccuracy: 12,
            verticalAccuracy: 8,
            timestamp: now.addingTimeInterval(-30),
        )
        XCTAssertTrue(LocationFixPolicy.isFresh(location, now: now))
        XCTAssertTrue(LocationFixPolicy.isUsable(location))
    }

    func testYesterdayCachedFixIsRejected() {
        let now = Date()
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0),
            altitude: 0,
            horizontalAccuracy: 25,
            verticalAccuracy: 8,
            timestamp: now.addingTimeInterval(-8 * 60 * 60),
        )
        XCTAssertFalse(LocationFixPolicy.isFresh(location, now: now))
    }

    func testNegativeAccuracyIsRejected() {
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0),
            altitude: 0,
            horizontalAccuracy: -1,
            verticalAccuracy: -1,
            timestamp: Date(),
        )
        XCTAssertFalse(LocationFixPolicy.isUsable(location))
    }

    func testGpsStaysWarmOnlyForShortAndMediumIntervals() {
        XCTAssertTrue(StationaryBackoff.keepsGpsWarm(10))
        XCTAssertTrue(StationaryBackoff.keepsGpsWarm(60))
        XCTAssertFalse(StationaryBackoff.keepsGpsWarm(180))
        XCTAssertFalse(StationaryBackoff.keepsGpsWarm(300))
    }

    func testWakeRegionRecentersOnlyAfterARealMove() {
        let center = CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0)
        let nearby = CLLocationCoordinate2D(latitude: 41.0002, longitude: 29.0)
        let farther = CLLocationCoordinate2D(latitude: 41.002, longitude: 29.0)
        XCTAssertTrue(WakeRegion.shouldRecenter(monitoredCenter: nil, next: center))
        XCTAssertFalse(WakeRegion.shouldRecenter(monitoredCenter: center, next: nearby))
        XCTAssertTrue(WakeRegion.shouldRecenter(monitoredCenter: center, next: farther))
    }

    func testRelaunchAcceptsSameDayFixOlderThanLiveWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12, minute: 0))!
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0),
            altitude: 0,
            horizontalAccuracy: 20,
            verticalAccuracy: 10,
            timestamp: now.addingTimeInterval(-8 * 60),
        )
        XCTAssertFalse(LocationFixPolicy.isFresh(location, now: now))
        XCTAssertTrue(LocationFixPolicy.isAcceptableOnRelaunch(location, now: now, calendar: calendar))
    }

    func testRelaunchRejectsYesterdayFix() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 0, minute: 5))!
        let timestamp = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 23, minute: 58))!
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.0, longitude: 29.0),
            altitude: 0,
            horizontalAccuracy: 20,
            verticalAccuracy: 10,
            timestamp: timestamp,
        )
        XCTAssertFalse(LocationFixPolicy.isAcceptableOnRelaunch(location, now: now, calendar: calendar))
    }
}

final class RelocationConfirmTests: XCTestCase {
    private let kurtkoy = TrackPoint(timeMillis: 0, lat: 40.91, lon: 29.32, acc: nil)

    private func ankara(_ index: Int) -> TrackPoint {
        TrackPoint(
            timeMillis: 2 * 3_600_000 + Int64(index) * 60_000,
            lat: 40.128,
            lon: 32.995 + Double(index) * 0.002,
            acc: nil,
        )
    }

    func testThirdSimilarFixCommits() {
        var cluster: [TrackPoint] = []
        var outcome: RelocationConfirm.Outcome?
        for i in 0..<3 {
            outcome = RelocationConfirm.decide(lastCommitted: kurtkoy, cluster: cluster, candidate: ankara(i))
            if case .hold(let next) = outcome {
                cluster = next
            }
        }
        if case .commit(let committed) = outcome {
            XCTAssertEqual(3, committed.count)
        } else {
            XCTFail("expected commit, got \(String(describing: outcome))")
        }
    }

    func testSingleFarFixIsHeld() {
        let out = RelocationConfirm.decide(lastCommitted: kurtkoy, cluster: [], candidate: ankara(0))
        if case .hold(let cluster) = out {
            XCTAssertEqual(1, cluster.count)
        } else {
            XCTFail("expected hold")
        }
    }
}
