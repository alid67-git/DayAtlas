import MapKit
import SwiftUI

/// MapKit host: healed polylines, start/end, dwells, jump markers.
struct RouteMapView: UIViewRepresentable {
    let points: [TrackPoint]
    var dwellStops: [DwellStops.Stop] = []
    var jumps: [JumpFilter.Jump] = []
    var followsUser: Bool = false
    var onDwellTap: ((DwellStops.Stop) -> Void)?
    var onJumpTap: ((JumpFilter.Jump) -> Void)?

    private var displayPoints: [TrackPoint] {
        TrackHeal.withoutReconnectTeleports(points)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.showsCompass = false
        map.showsUserLocation = followsUser
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onDwellTap = onDwellTap
        context.coordinator.onJumpTap = onJumpTap
        context.coordinator.dwellStops = dwellStops
        context.coordinator.jumps = jumps
        map.showsUserLocation = followsUser
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })

        let drawn = displayPoints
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

        if !drawn.isEmpty {
            let coords = drawn.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            var region = regionThatFits(coords)
            region.span.latitudeDelta = max(region.span.latitudeDelta, 0.004)
            region.span.longitudeDelta = max(region.span.longitudeDelta, 0.004)
            map.setRegion(region, animated: false)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onDwellTap: ((DwellStops.Stop) -> Void)?
        var onJumpTap: ((JumpFilter.Jump) -> Void)?
        var dwellStops: [DwellStops.Stop] = []
        var jumps: [JumpFilter.Jump] = []

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = UIColor(red: 0.12, green: 0.44, blue: 0.36, alpha: 0.95)
                renderer.lineWidth = 4
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            if let dwell = annotation as? DwellAnnotation {
                let id = "dwell"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                    ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.markerTintColor = UIColor.systemOrange
                view.glyphImage = UIImage(systemName: "pause.circle.fill")
                view.canShowCallout = true
                return view
            }
            if annotation is JumpAnnotation {
                let id = "jump"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                    ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.markerTintColor = UIColor.systemRed
                view.glyphImage = UIImage(systemName: "exclamationmark.triangle.fill")
                view.canShowCallout = true
                return view
            }
            let id = "pin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.markerTintColor = annotation.title == "Başlangıç"
                ? UIColor.systemGreen
                : UIColor(red: 0.12, green: 0.44, blue: 0.36, alpha: 1)
            view.glyphImage = UIImage(systemName: annotation.title == "Başlangıç" ? "flag.fill" : "mappin")
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let dwell = view.annotation as? DwellAnnotation {
                onDwellTap?(dwell.stop)
                mapView.deselectAnnotation(view.annotation, animated: false)
            } else if let jump = view.annotation as? JumpAnnotation {
                onJumpTap?(jump.jump)
                mapView.deselectAnnotation(view.annotation, animated: false)
            }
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
