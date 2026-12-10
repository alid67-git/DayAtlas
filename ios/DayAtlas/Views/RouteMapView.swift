import MapKit
import SwiftUI

/// MapKit host showing gap-aware polylines + start/end annotations.
struct RouteMapView: UIViewRepresentable {
    let points: [TrackPoint]
    var followsUser: Bool = false

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.showsCompass = false
        map.showsUserLocation = followsUser
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.showsUserLocation = followsUser
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })

        let segments = RouteGaps.segments(points)
        for segment in segments where segment.count >= 2 {
            let coords = segment.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            let polyline = MKPolyline(coordinates: coords, count: coords.count)
            map.addOverlay(polyline)
        }

        if let first = points.first {
            let start = MKPointAnnotation()
            start.coordinate = CLLocationCoordinate2D(latitude: first.lat, longitude: first.lon)
            start.title = "Başlangıç"
            map.addAnnotation(start)
        }
        if let last = points.last, points.count > 1 {
            let end = MKPointAnnotation()
            end.coordinate = CLLocationCoordinate2D(latitude: last.lat, longitude: last.lon)
            end.title = "Son"
            map.addAnnotation(end)
        }

        if !points.isEmpty {
            let coords = points.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            var region = regionThatFits(coords)
            region.span.latitudeDelta = max(region.span.latitudeDelta, 0.004)
            region.span.longitudeDelta = max(region.span.longitudeDelta, 0.004)
            map.setRegion(region, animated: false)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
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
