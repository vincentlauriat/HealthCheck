import SwiftUI
import UniformTypeIdentifiers

/// La zone de dépôt d'un export Apple Santé : le héros de l'écran Données.
/// Hébergée par `SourcesView`, qui gère les marges — ici, aucun retrait
/// extérieur.
struct ImportView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var viewModel: ImportViewModel
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            dropZone

            if let summary = viewModel.lastSummary {
                let seen = summary.recordsSeen + summary.workoutsSeen + summary.sleepRecordsSeen
                let inserted = summary.recordsInserted + summary.workoutsInserted + summary.sleepRecordsInserted
                Label(
                    "\(seen.formatted()) éléments traités, \(inserted.formatted()) nouveaux",
                    systemImage: "checkmark.seal.fill"
                )
                .font(.callout)
                .foregroundStyle(HCColor.good)

                // Sans cette ligne, un import qui ne fait que compléter des
                // séances déjà connues annonce « 0 nouveaux » et donne à
                // croire qu'il n'a rien fait.
                if summary.workoutsEnriched > 0 {
                    Label(
                        "\(summary.workoutsEnriched.formatted()) séances complétées (distance, énergie ou trace jusque-là manquantes)",
                        systemImage: "arrow.triangle.merge"
                    )
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let error = viewModel.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(HCColor.alert)
                    .lineLimit(2)
            }
        }
    }

    /// Une carte héros teintée de la couleur de l'app, avec un filet
    /// pointillé intérieur qui prend la teinte dès qu'un fichier la survole.
    private var dropZone: some View {
        VStack(spacing: HCSpacing.md) {
            if viewModel.isImporting {
                ProgressView()
                    .controlSize(.small)
                Text("Import en cours… \(viewModel.elementsProcessed.formatted()) éléments")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .monospacedDigit()
            } else {
                IconBadge(systemImage: "square.and.arrow.down.on.square",
                          tint: isTargeted ? HCColor.brand : .secondary, size: 44)
                Text("Glissez votre export Apple Santé (.zip) ici")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                Button("Choisir un fichier…") {
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [UTType.zip]
                    panel.allowsMultipleSelection = false
                    if panel.runModal() == .OK, let url = panel.url {
                        Task { await viewModel.importZip(at: url) }
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(HCSpacing.xl)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 170)
        .hcHeroCard(tint: HCColor.brand, padding: 0)
        .overlay(
            RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous)
                .inset(by: 6)
                .strokeBorder(
                    isTargeted ? HCColor.brand : HCColor.cardStroke,
                    style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                )
        )
        .animation(HCMotion.animation(.easeInOut(duration: 0.15), reduceMotion: reduceMotion), value: isTargeted)
        .onDrop(of: [UTType.zip], isTargeted: $isTargeted) { providers in
            guard let provider = providers.first else { return false }
            provider.loadInPlaceFileRepresentation(forTypeIdentifier: UTType.zip.identifier) { url, _, _ in
                guard let url else { return }
                Task { @MainActor in await viewModel.importZip(at: url) }
            }
            return true
        }
    }
}
