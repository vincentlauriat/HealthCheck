import SwiftUI

/// En-tête commun des écrans : la date du jour en petites capitales, puis le
/// verdict de l'écran. Sur un écran large, il remplace le grand titre de
/// navigation ; sans verdict, le nom de la section en tient lieu.
struct CompanionScreenHeader: View {
    let section: CompanionSection
    var verdict: String? = nil
    var tint: Color? = nil

    var body: some View {
        ScreenHeader(eyebrow: HCFormat.longDate(Date()),
                     title: verdict ?? section.title,
                     tint: tint)
    }
}
