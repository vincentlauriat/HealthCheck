import SwiftUI

/// Les observations du moteur, dans une seule carte : une ligne par
/// observation, l'icône teintée par le sentiment.
struct InsightList: View {
    let insights: [Insight]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(insights.enumerated()), id: \.element.title) { index, insight in
                InsightRow(insight: insight)
                if index < insights.count - 1 {
                    Divider().padding(.vertical, HCSpacing.md)
                }
            }
        }
        .hcCard()
    }
}

struct InsightRow: View {
    let insight: Insight

    private var tint: Color {
        switch insight.sentiment {
        case .positive: return HCColor.good
        case .warning: return HCColor.caution
        case .neutral: return .blue
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            IconBadge(systemImage: insight.systemImage, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title).font(.callout.weight(.semibold))
                Text(insight.message)
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}
