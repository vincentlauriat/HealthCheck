import SwiftUI
import Charts

/// Carte de graphique : en-tête de section, puis le graphique dans une
/// surface. `trailing` accueille une légende ou un sélecteur.
struct ChartCard<Content: View, Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var height: CGFloat = 200
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    init(_ title: String, subtitle: String? = nil, height: CGFloat = 200,
         @ViewBuilder trailing: @escaping () -> Trailing,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.height = height
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader(title, subtitle: subtitle, trailing: trailing)
            content()
                .frame(height: height)
        }
        .hcCard()
    }
}

extension ChartCard where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, height: CGFloat = 200,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(title, subtitle: subtitle, height: height, trailing: { EmptyView() }, content: content)
    }
}

/// Un point survolable d'une série datée.
struct HoverPoint: Equatable {
    let date: Date
    let value: Double
}

/// Lecture au survol : un trait vertical, un point sur la courbe et une
/// bulle « date · valeur » qui suit la souris. À poser sur un `Chart` dont
/// l'axe X est une `Date`.
private struct ChartHoverReadout: ViewModifier {
    let points: [HoverPoint]
    let tint: Color
    let format: (Double) -> String
    let dateFormat: (Date) -> String

    @State private var hovered: HoverPoint?

    func body(content: Content) -> some View {
#if os(macOS)
        content.chartOverlay { proxy in
            GeometryReader { geo in
                if let anchor = proxy.plotFrame {
                    let plot = geo[anchor]
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                let x = location.x - plot.origin.x
                                guard plot.contains(location), let date: Date = proxy.value(atX: x) else {
                                    hovered = nil
                                    return
                                }
                                hovered = nearest(to: date)
                            case .ended:
                                hovered = nil
                            }
                        }
                    if let hovered,
                       let x = proxy.position(forX: hovered.date),
                       let y = proxy.position(forY: hovered.value) {
                        let px = plot.origin.x + x
                        let py = plot.origin.y + y
                        Path { path in
                            path.move(to: CGPoint(x: px, y: plot.minY))
                            path.addLine(to: CGPoint(x: px, y: plot.maxY))
                        }
                        .stroke(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        Circle()
                            .fill(tint)
                            .overlay(Circle().strokeBorder(HCColor.cardFill, lineWidth: 2))
                            .frame(width: 10, height: 10)
                            .position(x: px, y: py)
                        readout(for: hovered)
                            .fixedSize()
                            .position(x: min(max(px, plot.minX + 60), plot.maxX - 60), y: plot.minY + 14)
                    }
                }
            }
        }
#else
        // Le toucher arrive avec la tâche suivante ; d'ici là, pas de lecture.
        content
#endif
    }

    private func readout(for point: HoverPoint) -> some View {
        HStack(spacing: 6) {
            Text(dateFormat(point.date)).foregroundStyle(.secondary)
            Text(format(point.value)).fontWeight(.semibold).monospacedDigit()
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(HCColor.cardStroke))
    }

    private func nearest(to date: Date) -> HoverPoint? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
}

extension View {
    /// Lecture au survol d'une série datée.
    func chartHoverReadout(points: [HoverPoint], tint: Color,
                           dateFormat: @escaping (Date) -> String = HCFormat.shortDate,
                           format: @escaping (Double) -> String) -> some View {
        modifier(ChartHoverReadout(points: points, tint: tint, format: format, dateFormat: dateFormat))
    }
}

/// Bandeau min · moyenne · max d'une série, sous un graphique.
struct SeriesStatsStrip: View {
    let values: [Double]
    let unit: String
    var precision: Int = 1

    var body: some View {
        if let min = values.min(), let max = values.max(), !values.isEmpty {
            let mean = values.reduce(0, +) / Double(values.count)
            HStack(spacing: HCSpacing.xl) {
                stat("Min", min)
                stat("Moyenne", mean)
                stat("Max", max)
                Spacer(minLength: 0)
            }
        }
    }

    private func stat(_ label: String, _ value: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(label).hcEyebrow()
            Text(value.formatted(.number.precision(.fractionLength(0...precision))))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
            if !unit.isEmpty {
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
