import Sparkle
import SwiftUI

/// Fenêtre Réglages (⌘,) : rien de nouveau, les réglages qui existaient déjà
/// ailleurs. Les sources connectées (Withings, iPhone) sont les mêmes lignes
/// que dans Données, sur les mêmes modèles ; les mises à jour sont celles de
/// Sparkle (recherche automatique, absente des builds de développement).
struct SettingsView: View {
    @ObservedObject var withingsViewModel: WithingsViewModel
    @ObservedObject var companionViewModel: CompanionViewModel
    /// `nil` en Debug : pas de Sparkle dans un build de développement.
    let updater: SPUUpdater?

    var body: some View {
        TabView {
            SourcesSettingsTab(withingsViewModel: withingsViewModel, companionViewModel: companionViewModel)
                .tabItem { Label("Sources", systemImage: "antenna.radiowaves.left.and.right") }
            UpdatesSettingsTab(updater: updater)
                .tabItem { Label("Mises à jour", systemImage: "arrow.down.circle") }
        }
        .frame(width: 760)
    }
}

struct SourcesSettingsTab: View {
    @ObservedObject var withingsViewModel: WithingsViewModel
    @ObservedObject var companionViewModel: CompanionViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            Text("Les sources qui alimentent la base locale. L'export Apple Santé s'importe depuis Données.")
                .font(.callout)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                WithingsCard(viewModel: withingsViewModel)
                Divider().padding(.vertical, HCSpacing.md)
                CompanionCard(viewModel: companionViewModel)
            }
            .hcCard()
        }
        .padding(HCSpacing.xl)
    }
}

struct UpdatesSettingsTab: View {
    let updater: SPUUpdater?

    var body: some View {
        Form {
            if let updater {
                SparkleSettings(updater: updater)
            } else {
                LabeledContent("Mises à jour") {
                    Text("Désactivées dans les builds de développement.")
                        .foregroundStyle(HCColor.secondaryText)
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Le réglage de Sparkle lui-même (`automaticallyChecksForUpdates`, gardé par
/// Sparkle dans `SUEnableAutomaticChecks`), pas une copie.
private struct SparkleSettings: View {
    let updater: SPUUpdater
    @State private var automaticallyChecks: Bool
    @StateObject private var checker: CheckForUpdatesViewModel

    init(updater: SPUUpdater) {
        self.updater = updater
        _automaticallyChecks = State(initialValue: updater.automaticallyChecksForUpdates)
        _checker = StateObject(wrappedValue: CheckForUpdatesViewModel(updater: updater))
    }

    var body: some View {
        Toggle("Rechercher automatiquement les mises à jour", isOn: $automaticallyChecks)
            .onChange(of: automaticallyChecks) { _, value in updater.automaticallyChecksForUpdates = value }
        LabeledContent("Version installée") {
            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
        }
        Button("Rechercher maintenant…") { updater.checkForUpdates() }
            .disabled(!checker.canCheckForUpdates)
    }
}
