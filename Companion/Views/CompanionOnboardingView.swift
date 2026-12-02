import HealthKit
import SwiftUI

/// Premier lancement : avant que iOS ne demande l'accès à Santé, dire ce que
/// fait l'app, ce qu'elle lit et où vont les données. « Continuer » lance
/// ensuite la demande système — jamais l'inverse.
enum CompanionOnboarding {
    /// `UserDefaults` : vrai une fois « Continuer » touché.
    static let completedKey = "companion.onboardingCompleted"

    /// Crochets DEBUG des captures et des tests d'interface.
    enum Fixture: Equatable {
        /// Lancement ordinaire.
        case none
        /// Base de capture (`HC_FIXTURE_DB`) : jamais d'écran d'accueil, il
        /// masquerait l'écran que le test vient voir.
        case skip
        /// `HC_FIXTURE_ONBOARDING=1` : l'écran d'accueil à chaque lancement.
        case force

        init(environment: [String: String]) {
            if environment["HC_FIXTURE_ONBOARDING"] == "1" {
                self = .force
            } else if environment["HC_FIXTURE_DB"] != nil {
                self = .skip
            } else {
                self = .none
            }
        }
    }

    /// Montrer l'écran d'accueil ? Pas une fois passé, et pas à qui a déjà
    /// répondu à la demande système (mise à jour depuis une version sans
    /// écran d'accueil) : HealthKit dit alors `.unnecessary`. Un état inconnu
    /// (erreur de HealthKit) le montre au premier plan : expliquer de trop
    /// vaut mieux que demander sans dire pourquoi. Jamais en arrière-plan
    /// (réveil par la livraison HealthKit) : personne ne le verrait, et
    /// l'attendre priverait le processus d'ingestion et de synchro.
    static func shouldShow(completed: Bool, requestStatus: HKAuthorizationRequestStatus,
                           fixture: Fixture, isForeground: Bool = true) -> Bool {
        switch fixture {
        case .force: return true
        case .skip: return false
        case .none: return isForeground && !completed && requestStatus != .unnecessary
        }
    }

    /// Mise à jour depuis une version sans écran d'accueil : la demande
    /// système a déjà eu sa réponse, on retient l'écran comme passé pour ne
    /// plus jamais dépendre de HealthKit à ce sujet.
    static func shouldMarkCompleted(completed: Bool, requestStatus: HKAuthorizationRequestStatus,
                                    fixture: Fixture) -> Bool {
        fixture == .none && !completed && requestStatus == .unnecessary
    }
}

struct CompanionOnboardingView: View {
    let onContinue: () -> Void

    /// Une colonne de lecture, même déplié ou en paysage.
    private static let readableWidth: CGFloat = 600

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                VStack(alignment: .leading, spacing: HCSpacing.sm) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(HCColor.brand)
                        .accessibilityHidden(true)
                    Text("Bienvenue dans HealthCheck")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Vos données Santé, analysées sur votre iPhone et envoyées à votre Mac.")
                        .font(.title3)
                        .foregroundStyle(HCColor.secondaryText)
                }

                OnboardingRow(
                    systemImage: "chart.xyaxis.line",
                    title: "Ce que fait l'app",
                    text: "Une forme du jour, votre sommeil, votre activité et votre plan d'entraînement, "
                        + "comparés à vos propres moyennes plutôt qu'à des normes générales.")
                OnboardingRow(
                    systemImage: "heart.fill",
                    title: "Les données lues dans Santé",
                    text: "Pas, distance, énergie active, temps d'exercice, fréquence cardiaque et FC repos, "
                        + "VFC, VO₂max, poids et composition corporelle, sommeil, séances et leurs tracés GPS. "
                        + "HealthCheck lit ces données ; il n'écrit jamais dans Santé.")
                OnboardingRow(
                    systemImage: "lock.shield.fill",
                    title: "Elles restent chez vous",
                    text: "Tout est calculé sur l'iPhone. L'envoi au Mac passe uniquement par votre réseau "
                        + "local, sans compte ni cloud ; le poids et la composition corporelle ne quittent "
                        + "jamais l'iPhone. Vous pouvez changer l'accès à tout moment dans "
                        + "Réglages › Santé › Accès aux données.")

                // Aux tailles d'accessibilité, un bas d'écran épinglé
                // mangerait la moitié de l'écran : il suit alors le texte.
                if dynamicTypeSize.isAccessibilitySize {
                    footer
                }
            }
            .padding(.horizontal, HCSpacing.xl)
            .padding(.top, HCSpacing.xxl)
            .padding(.bottom, HCSpacing.xl)
            .frame(maxWidth: Self.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            if !dynamicTypeSize.isAccessibilitySize {
                footer
                    .padding(.horizontal, HCSpacing.xl)
                    .padding(.vertical, HCSpacing.md)
                    .frame(maxWidth: Self.readableWidth)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
        .background(HCColor.screenBackground)
    }

    private var footer: some View {
        VStack(spacing: HCSpacing.sm) {
            Text("À l'étape suivante, iOS vous demande quelles données partager.")
                .font(.footnote)
                .foregroundStyle(HCColor.secondaryText)
                .multilineTextAlignment(.center)
            Button(action: onContinue) {
                Text("Continuer")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, HCSpacing.xs)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("onboarding.continue")
        }
    }
}

private struct OnboardingRow: View {
    let systemImage: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            IconBadge(systemImage: systemImage, tint: HCColor.brand, size: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: HCSpacing.xs) {
                Text(title).font(.headline)
                Text(text)
                    .font(.body)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Accueil") {
    CompanionOnboardingView(onContinue: {})
}
