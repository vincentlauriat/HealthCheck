import SwiftUI

/// Ligne iPhone de l'écran Données : l'état de l'appairage, le code quand
/// un appairage est en cours, et les actions. Sans chrome propre —
/// `SourcesView` la place dans une carte commune avec la ligne Withings.
struct CompanionCard: View {
    @ObservedObject var viewModel: CompanionViewModel

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            IconBadge(systemImage: "iphone", tint: HCColor.Metric.blue, size: 36)

            VStack(alignment: .leading, spacing: HCSpacing.xs) {
                Text("iPhone").font(.headline)
                Text("Synchronisation directe depuis votre iPhone (réseau local)")
                    .font(.caption).foregroundStyle(HCColor.secondaryText)

                if let code = viewModel.pairingCode {
                    VStack(alignment: .leading, spacing: HCSpacing.sm) {
                        Text("Saisissez ce code dans l'app HealthCheck Companion :")
                            .font(.caption).foregroundStyle(HCColor.secondaryText)
                        HStack(spacing: HCSpacing.md) {
                            Text(code)
                                .font(.system(.title, design: .monospaced).bold())
                                .textSelection(.enabled)
                            Button("Annuler") { viewModel.cancelPairing() }
                                .buttonStyle(.bordered)
                        }
                    }
                    .padding(.top, HCSpacing.xs)
                }

                if let last = viewModel.lastSyncDate {
                    Text("Dernière synchro : \(HCFormat.relative(last))")
                        .font(.caption).foregroundStyle(HCColor.secondaryText)
                }
            }

            Spacer(minLength: HCSpacing.md)

            if viewModel.isPaired {
                StatusPill(text: "Appairé", state: .good)
            } else {
                StatusPill(text: "Non appairé", state: .neutral, systemImage: "circle.dashed")
            }

            // Pendant l'appairage, la seule action utile est « Annuler »,
            // déjà à côté du code.
            if viewModel.pairingCode == nil {
                if viewModel.isPaired {
                    HStack(spacing: HCSpacing.sm) {
                        Button("Ré-appairer…") { viewModel.beginPairing() }
                            .buttonStyle(.bordered)
                        Button("Dissocier") { viewModel.unpair() }
                            .buttonStyle(.bordered)
                    }
                } else {
                    Button("Appairer…") { viewModel.beginPairing() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}
