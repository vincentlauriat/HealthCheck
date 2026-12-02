import SwiftUI

/// Ligne Withings de l'écran Données : l'état de la connexion et ses
/// actions. Sans chrome propre — `SourcesView` la place dans une carte
/// commune avec la ligne iPhone.
struct WithingsCard: View {
    @ObservedObject var viewModel: WithingsViewModel

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            IconBadge(systemImage: "scalemass.fill", tint: HCColor.Metric.cyan, size: 36)

            VStack(alignment: .leading, spacing: HCSpacing.xs) {
                Text("Withings").font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(HCColor.secondaryText)

                if case .error(let message) = viewModel.status {
                    Text(message).font(.caption).foregroundStyle(HCColor.alert)
                }
                if let summary = viewModel.lastSyncSummary {
                    Text(summary).font(.caption).foregroundStyle(HCColor.secondaryText)
                } else if let last = viewModel.lastSyncDate {
                    Text("Dernière synchro : \(HCFormat.relative(last))")
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                }
            }

            Spacer(minLength: HCSpacing.md)

            statusPill
            actions
        }
    }

    private var subtitle: String {
        switch viewModel.status {
        case .unconfigured:
            return "Configuration absente (withings.json)"
        case .disconnected:
            return "Composition corporelle complète : muscle, eau, os, graisse viscérale"
        default:
            return "Lecture directe depuis le cloud Withings"
        }
    }

    @ViewBuilder
    private var statusPill: some View {
        switch viewModel.status {
        case .connected, .syncing:
            StatusPill(text: "Connecté", state: .good)
        case .unconfigured:
            StatusPill(text: "Non configuré", state: .caution, systemImage: "exclamationmark.triangle.fill")
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: HCSpacing.sm) {
            switch viewModel.status {
            case .unconfigured:
                EmptyView()
            case .disconnected, .error:
                Button("Connecter Withings") { viewModel.connect() }
                    .buttonStyle(.borderedProminent)
            case .connecting:
                ProgressView().controlSize(.small)
                Text("Autorisation dans le navigateur…").font(.caption).foregroundStyle(HCColor.secondaryText)
            case .connected:
                Button("Synchroniser") { viewModel.sync() }
                    .buttonStyle(.borderedProminent)
                Button("Déconnecter") { viewModel.disconnect() }
                    .buttonStyle(.bordered)
            case .syncing:
                ProgressView().controlSize(.small)
                Text("Synchronisation…").font(.caption).foregroundStyle(HCColor.secondaryText)
            }
        }
    }
}
