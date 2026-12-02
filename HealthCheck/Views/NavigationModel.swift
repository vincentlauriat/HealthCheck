import SwiftUI

/// Les sections de l'app, dans l'ordre de la barre latérale. Le groupe
/// encode une vraie différence de rythme : ce qu'on lit chaque matin, ce
/// qu'on suit chaque semaine, ce qu'on consulte de temps en temps.
enum SidebarSelection: String, Hashable, CaseIterable, Identifiable {
    case home, sleep, activity
    case training, workouts
    case body, trends, correlations
    case data

    var id: String { rawValue }

    enum Group: String, CaseIterable {
        case today = "Aujourd'hui"
        case training = "Entraînement"
        case analysis = "Analyse"
        case sources = "Sources"
    }

    var group: Group {
        switch self {
        case .home, .sleep, .activity: return .today
        case .training, .workouts: return .training
        case .body, .trends, .correlations: return .analysis
        case .data: return .sources
        }
    }

    var title: String {
        switch self {
        case .home: return "Accueil"
        case .sleep: return "Sommeil"
        case .activity: return "Effort"
        case .training: return "Plan"
        case .workouts: return "Séances"
        case .body: return "Corps"
        case .trends: return "Tendances"
        case .correlations: return "Corrélations"
        case .data: return "Données"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "heart.text.square.fill"
        case .sleep: return "moon.zzz.fill"
        case .activity: return "flame.fill"
        case .training: return "target"
        case .workouts: return "figure.run"
        case .body: return "scalemass.fill"
        case .trends: return "chart.line.uptrend.xyaxis"
        case .correlations: return "arrow.triangle.branch"
        case .data: return "externaldrive.fill.badge.icloud"
        }
    }

    /// Teinte de l'icône dans la barre latérale : celle de la métrique
    /// phare de la section, pour que l'œil retrouve la section par sa couleur.
    var tint: Color {
        switch self {
        case .home: return HCColor.Metric.pink
        case .sleep: return HCColor.Metric.indigo
        case .activity: return HCColor.Metric.orange
        case .training: return HCColor.brand
        case .workouts: return HCColor.Metric.green
        case .body: return HCColor.Metric.purple
        case .trends: return HCColor.Metric.blue
        case .correlations: return HCColor.Metric.mint
        case .data: return .gray
        }
    }

    static func sections(in group: Group) -> [SidebarSelection] {
        allCases.filter { $0.group == group }
    }
}

/// La section ouverte, partagée entre la fenêtre et le menu « Aller à ».
@MainActor
final class NavigationModel: ObservableObject {
    @Published var selection: SidebarSelection? = .home
}
