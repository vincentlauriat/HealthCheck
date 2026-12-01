import SwiftUI

/// Titre de section : un eyebrow en capitales, un sous-titre facultatif,
/// et une zone d'actions à droite (sélecteur de période, bouton).
struct SectionHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Aux tailles d'accessibilité, la zone d'actions passe sous le titre :
        // côte à côte, l'un des deux finirait coupé.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: HCSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: HCSpacing.md))
        layout {
            VStack(alignment: .leading, spacing: 3) {
                // Un titre de section : le rotor de VoiceOver passe de l'un à
                // l'autre avec « En-têtes ».
                Text(title).hcEyebrow()
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            trailing()
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// En-tête d'écran : la date ou le contexte en eyebrow, puis la phrase ou
/// le titre qui résume l'écran.
struct ScreenHeader: View {
    let eyebrow: String
    let title: String
    var tint: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            Text(eyebrow).hcEyebrow()
            HStack(alignment: .top, spacing: HCSpacing.md) {
                if let tint {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(tint)
                        .frame(width: 4)
                }
                Text(title)
                    .font(HCType.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
