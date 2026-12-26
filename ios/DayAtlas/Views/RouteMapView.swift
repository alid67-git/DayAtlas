import MapKit
import SwiftUI

/// MapKit host: healed polylines, start/end, dwells, jumps, note pins, tap→nearest point.
struct RouteMapView: UIViewRepresentable {
    let points: [TrackPoint]
    var dwellStops: [DwellStops.Stop] = []
    var jumps: [JumpFilter.Jump] = []
    /// Point arrival millis that have a note/photo but are not covered by a dwell pin.
    var noteKeys: [Int64] = []
    var followsUser: Bool = false
    /// Changes when the visible day changes. A new key refits the camera once.
    var fitKey: String = ""
    /// Bumped by the center button. A new value moves the camera to [centerCoordinate].
    var recenterID: Int = 0
    var centerLatitude: Double?
    var centerLongitude: Double?
    var onDwellTap: ((DwellStops.Stop) -> Void)?
    var onJumpTap: ((JumpFilter.Jump) -> Void)?
    var onPointTap: ((TrackPoint) -> Void)?

    private var displayPoints: [TrackPoint] {
        TrackHeal.withoutReconnectTeleports(points)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.showsCompass = false
        map.showsUserLocation = followsUser
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.delegate = context.coordinator
        map.addGestureRecognizer(tap)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let drawn = displayPoints
        context.coordinator.points = points
        context.coordinator.displayPoints = drawn
        context.coordinator.dwellStops = dwellStops
        context.coordinator.jumps = jumps
        context.coordinator.onDwellTap = onDwellTap
        context.coordinator.onJumpTap = onJumpTap
        context.coordinator.onPointTap = onPointTap
        map.showsUserLocation = followsUser
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })

        let segments = RouteGaps.segments(drawn)
        for segment in segments where segment.count >= 2 {
            let coords = segment.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            let polyline = MKPolyline(coordinates: coords, count: coords.count)
            map.addOverlay(polyline)
        }

        if let first = drawn.first {
            let start = MKPointAnnotation()
            start.coordinate = CLLocationCoordinate2D(latitude: first.lat, longitude: first.lon)
            start.title = "Başlangıç"
            map.addAnnotation(start)
        }
        if let last = drawn.last, drawn.count > 1 {
            let end = MKPointAnnotation()
            end.coordinate = CLLocationCoordinate2D(latitude: last.lat, longitude: last.lon)
            end.title = "Son"
            map.addAnnotation(end)
        }

        for stop in dwellStops {
            map.addAnnotation(DwellAnnotation(stop: stop))
        }
        for jump in jumps {
            map.addAnnotation(JumpAnnotation(jump: jump))
        }

        let dwellKeys = Set(dwellStops.map(\.noteKey))
        for key in noteKeys where !dwellKeys.contains(key) {
            if let point = points.first(where: { $0.timeMillis == key }) {
                map.addAnnotation(NoteAnnotation(point: point))
            }
        }

        let key = fitKey.isEmpty ? (drawn.first.map { String($0.timeMillis) } ?? "") : fitKey
        if context.coordinator.fittedKey != key {
            context.coordinator.fittedKey = key
            context.coordinator.userAdjustedCamera = false
        }
        // Live GPS refreshes call updateUIView often. Refitting every time
        // snaps a pinch-zoom straight back out to the whole track.
        if !drawn.isEmpty,
           !context.coordinator.userAdjustedCamera,
           !Coordinator.userIsGesturing(on: map) {
            let coords = drawn.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            var region = regionThatFits(coords)
            region.span.latitudeDelta = max(region.span.latitudeDelta, 0.004)
            region.span.longitudeDelta = max(region.span.longitudeDelta, 0.004)
            context.coordinator.applyingFit = true
            map.setRegion(region, animated: false)
            context.coordinator.applyingFit = false
        }
        if context.coordinator.appliedRecenterID == nil {
            context.coordinator.appliedRecenterID = recenterID
        } else if recenterID > (context.coordinator.appliedRecenterID ?? 0),
                  let centerLatitude,
                  let centerLongitude {
            context.coordinator.appliedRecenterID = recenterID
            context.coordinator.userAdjustedCamera = true
            var region = map.region
            region.center = CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude)
            // A day overview is too wide to see where you are. Keep a close zoom
            // if the person already pinched in.
            if region.span.latitudeDelta > 0.04 || region.span.longitudeDelta > 0.04 {
                region.span = MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
            }
            context.coordinator.applyingFit = true
            map.setRegion(region, animated: true)
            context.coordinator.applyingFit = false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var points: [TrackPoint] = []
        var displayPoints: [TrackPoint] = []
        var dwellStops: [DwellStops.Stop] = []
        var jumps: [JumpFilter.Jump] = []
        var onDwellTap: ((DwellStops.Stop) -> Void)?
        var onJumpTap: ((JumpFilter.Jump) -> Void)?
        var onPointTap: ((TrackPoint) -> Void)?
        var fittedKey = ""
        var userAdjustedCamera = false
        var applyingFit = false
        var appliedRecenterID: Int?

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            guard !applyingFit else { return }
            if Self.userIsGesturing(on: mapView) {
                userAdjustedCamera = true
            }
        }

        static func userIsGesturing(on mapView: MKMapView) -> Bool {
            let recognizers = (mapView.gestureRecognizers ?? []) + mapView.subviews.flatMap { $0.gestureRecognizers ?? [] }
            return recognizers.contains { recognizer in
                recognizer.state == .began || recognizer.state == .changed || recognizer.state == .ended
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = UIColor(red: 0.85, green: 0.12, blue: 0.12, alpha: 0.95)
                renderer.lineWidth = 4
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            if annotation is DwellAnnotation {
                return marker(mapView, annotation, id: "dwell", tint: .systemOrange, glyph: "pause.circle.fill")
            }
            if annotation is JumpAnnotation {
                return marker(mapView, annotation, id: "jump", tint: .systemRed, glyph: "exclamationmark.triangle.fill")
            }
            if annotation is NoteAnnotation {
                return marker(mapView, annotation, id: "note", tint: .systemPurple, glyph: "text.bubble.fill")
            }
            let id = "pin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.markerTintColor = annotation.title == "Başlangıç"
                ? UIColor.systemGreen
                : UIColor(red: 0.85, green: 0.12, blue: 0.12, alpha: 1)
            view.glyphImage = UIImage(systemName: annotation.title == "Başlangıç" ? "flag.fill" : "mappin")
            return view
        }

        private func marker(
            _ mapView: MKMapView,
            _ annotation: MKAnnotation,
            id: String,
            tint: UIColor,
            glyph: String,
        ) -> MKMarkerAnnotationView {
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.markerTintColor = tint
            view.glyphImage = UIImage(systemName: glyph)
            view.canShowCallout = true
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let dwell = view.annotation as? DwellAnnotation {
                onDwellTap?(dwell.stop)
                mapView.deselectAnnotation(view.annotation, animated: false)
            } else if let jump = view.annotation as? JumpAnnotation {
                onJumpTap?(jump.jump)
                mapView.deselectAnnotation(view.annotation, animated: false)
            } else if let note = view.annotation as? NoteAnnotation {
                onPointTap?(note.point)
                mapView.deselectAnnotation(view.annotation, animated: false)
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let map = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: map)
            // Ignore taps that hit an annotation callout/marker — didSelect handles those.
            let coords = map.convert(point, toCoordinateFrom: map)
            guard let hit = TrackPointLookup.nearest(
                points: points,
                lat: coords.latitude,
                lon: coords.longitude,
            ) else { return }
            if let dwell = TrackPointLookup.dwellCovering(dwells: dwellStops, index: hit.index) {
                onDwellTap?(dwell)
            } else {
                onPointTap?(hit.point)
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer,
        ) -> Bool {
            true
        }
    }

    private func regionThatFits(_ coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
        var minLat = coords[0].latitude
        var maxLat = coords[0].latitude
        var minLon = coords[0].longitude
        var maxLon = coords[0].longitude
        for c in coords {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2,
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * 1.4, 0.004),
            longitudeDelta: max((maxLon - minLon) * 1.4, 0.004),
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}

final class DwellAnnotation: NSObject, MKAnnotation {
    let stop: DwellStops.Stop
    var coordinate: CLLocationCoordinate2D
    var title: String?

    init(stop: DwellStops.Stop) {
        self.stop = stop
        self.coordinate = CLLocationCoordinate2D(latitude: stop.lat, longitude: stop.lon)
        let mins = max(1, stop.durationMillis / 60_000)
        self.title = "\(mins) dk"
        super.init()
    }
}

final class JumpAnnotation: NSObject, MKAnnotation {
    let jump: JumpFilter.Jump
    var coordinate: CLLocationCoordinate2D
    var title: String?

    init(jump: JumpFilter.Jump) {
        self.jump = jump
        self.coordinate = CLLocationCoordinate2D(latitude: jump.point.lat, longitude: jump.point.lon)
        self.title = "Atlama"
        super.init()
    }
}

final class NoteAnnotation: NSObject, MKAnnotation {
    let point: TrackPoint
    var coordinate: CLLocationCoordinate2D
    var title: String?

    init(point: TrackPoint) {
        self.point = point
        self.coordinate = CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon)
        self.title = "Not"
        super.init()
    }
}
