import SwiftUI
import MapKit

/// Trace GPS d'une séance, lue depuis le fichier GPX local. Équivalent iOS de
/// `RouteMapView` (macOS) : même parseur partagé, même trait, dans le
/// chrome des cartes.
struct CompanionRouteMapView: View {
    let routeURL: URL
    /// La trace est le sujet du détail d'une séance : assez haute pour
    /// lire le parcours sans zoomer.
    var height: CGFloat = 320
    @State private var points: [CLLocationCoordinate2D] = []
    @State private var parsed = false

    var body: some View {
        Group {
            if !points.isEmpty {
                Map(initialPosition: .automatic, interactionModes: [.zoom, .pan]) {
                    MapPolyline(coordinates: points)
                        .stroke(.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: HCRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: HCRadius.card, style: .continuous)
                        .strokeBorder(HCColor.cardStroke, lineWidth: 1)
                )
                .accessibilityLabel("Trace GPS de la séance")
            } else if parsed {
                Label("Trace illisible.", systemImage: "map")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hcInset()
            } else {
                ProgressView()
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .hcCard(padding: 0)
            }
        }
        .task(id: routeURL) {
            let url = routeURL
            // Le parsing XML sort du MainActor : les GPX d'une sortie longue
            // font quelques centaines de Ko. La conversion en
            // `CLLocationCoordinate2D`, elle, reste ici — le type n'est pas
            // `Sendable` et ne peut pas franchir la frontière.
            let raw = await Task.detached(priority: .userInitiated) { () -> [RoutePoint] in
                guard let data = try? Data(contentsOf: url) else { return [] }
                return GPXParser.points(from: data)
            }.value
            points = raw.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            parsed = true
        }
    }
}
