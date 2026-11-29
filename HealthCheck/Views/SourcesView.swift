import SwiftUI

/// L'écran « Données » : d'où viennent les chiffres, à quand remonte chaque
/// source, et comment en ajouter. L'import est le héros ; les deux autres
/// sources sont des lignes d'état avec leurs actions.
struct SourcesView: View {
    @ObservedObject var importViewModel: ImportViewModel
    @ObservedObject var withingsViewModel: WithingsViewModel
    @ObservedObject var companionViewModel: CompanionViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                ScreenHeader(eyebrow: "Sources de données",
                             title: "Trois façons d'alimenter la base locale : un export Apple Santé, "
                                  + "la balance Withings et l'iPhone appairé.")

                SectionHeader("Export Apple Santé",
                              subtitle: "Réglages › Santé › Exporter toutes les données, puis déposez le .zip ici.")
                ImportView(viewModel: importViewModel)

                SectionHeader("Sources connectées")
                VStack(spacing: 0) {
                    WithingsCard(viewModel: withingsViewModel)
                    Divider().padding(.vertical, HCSpacing.md)
                    CompanionCard(viewModel: companionViewModel)
                }
                .hcCard()
            }
            .hcScreen()
        }
    }
}
