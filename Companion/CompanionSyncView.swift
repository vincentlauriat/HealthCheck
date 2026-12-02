import SwiftUI

/// Écran « Réglages » : appairage au Mac, statut de synchronisation,
/// dépairage. Rien d'autre — le plan d'entraînement en cache, qui vivait ici,
/// est passé dans l'onglet Entraînement au SP3 : l'appairage est une
/// configuration, le plan est un contenu quotidien.
///
/// Même chrome que les autres écrans : sections en petites capitales,
/// cartes, et une pastille d'état pour l'appairage et le dernier envoi.
struct CompanionSyncView: View {
    @ObservedObject var viewModel: CompanionViewModel
    @State private var code = ""
    @State private var showUnpairConfirmation = false

    var body: some View {
        Group {
            if viewModel.isPaired {
                pairedContent
            } else {
                pairingContent
            }
        }
        .confirmationDialog(
            "Oublier ce Mac ?",
            isPresented: $showUnpairConfirmation,
            titleVisibility: .visible
        ) {
            Button("Oublier", role: .destructive) {
                viewModel.unpair()
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("L'appairage sera supprimé et la synchronisation s'arrêtera. Vous devrez saisir un nouveau code depuis votre Mac pour la reprendre.")
        }
        // Succès ou échec d'un envoi ou d'un appairage : le résultat arrive
        // après une attente réseau, souvent quand on ne regarde plus l'écran.
        .sensoryFeedback(trigger: viewModel.lastOutcome) { _, outcome in
            outcome.map { $0.succeeded ? .success : .error }
        }
    }

    private var pairedContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Synchronisation")
                    syncCard
                }

                if let error = viewModel.errorMessage {
                    InlineAlert(severity: .warning, message: error)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(error)
                }

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Appairage")
                    Button("Oublier ce Mac", role: .destructive) {
                        showUnpairConfirmation = true
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .hcScreen()
        }
        .background(HCColor.screenBackground)
    }

    private var pairingContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Appairage Mac",
                                  subtitle: "Sur votre Mac : HealthCheck > Données > carte iPhone > Appairer, puis saisissez le code ici.")

                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        StatusPill(text: "Non appairé", state: .neutral, systemImage: "macbook.and.iphone")
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Non appairé")

                        TextField("Code à 6 chiffres", text: $code)
                            .keyboardType(.numberPad)
                            .font(.system(.title2, design: .monospaced))
                            .textFieldStyle(.roundedBorder)

                        Button {
                            Task { await viewModel.submitPairingCode(code) }
                        } label: {
                            Label("Appairer", systemImage: "link")
                                .frame(maxWidth: .infinity)
                        }
                        .disabled(code.count != 6)
                        .buttonStyle(.borderedProminent)
                    }
                    .hcCard()
                }

                if let error = viewModel.errorMessage {
                    InlineAlert(severity: .warning, message: error)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(error)
                }
            }
            .hcScreen()
        }
        .background(HCColor.screenBackground)
    }

    private var syncCard: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            HStack(alignment: .center) {
                StatusPill(text: "Appairé", state: .good, systemImage: "macbook.and.iphone")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Appairé")
                Spacer()
                if viewModel.isSyncing {
                    ProgressView()
                }
            }

            if let last = viewModel.lastSyncDate {
                LabeledContent("Dernier envoi") {
                    let relative = last.formatted(.relative(presentation: .named))
                    StatusPill(text: relative, state: HCState(syncAge: Date.now.timeIntervalSince(last)))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(relative)
                }
                .font(.callout)
            }

            if let summary = viewModel.lastReportSummary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(HCColor.secondaryText)
            }

            Button {
                Task { await viewModel.syncNow() }
            } label: {
                Label(viewModel.isSyncing ? "Envoi en cours" : "Envoyer au Mac", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(viewModel.isSyncing)
            .buttonStyle(.borderedProminent)
        }
        .hcCard()
    }
}
