import SwiftUI
import MapKit

/// Carte de la trace GPS d'une séance : polyline sur fond standard, cadrage
/// automatique sur le contenu. Le GPX est chargé hors du MainActor.
struct RouteMapView: View {
    let routeURL: URL
    @State private var points: [RoutePoint] = []
    @State private var failed = false

    var body: some View {
        Group {
            if failed {
                ContentUnavailableView("Trace illisible", systemImage: "map")
            } else if points.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Map(initialPosition: .automatic, interactionModes: [.zoom, .pan]) {
                    MapPolyline(coordinates: points.map {
                        CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                    })
                    .stroke(.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .task(id: routeURL) {
            let url = routeURL
            let loaded = await Task.detached(priority: .userInitiated) { () -> [RoutePoint] in
                guard let data = try? Data(contentsOf: url) else { return [] }
                return GPXParser.points(from: data)
            }.value
            if loaded.isEmpty { failed = true } else { points = loaded }
        }
    }
}
