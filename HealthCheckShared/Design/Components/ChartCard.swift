import SwiftUI
import Charts
#if os(iOS)
import UIKit
#endif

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

#if os(iOS)
/// Appui maintenu (`ChartReadout.holdDuration`) puis glissé, en UIKit : la
/// position du doigt tant que l'appui dure, `nil` quand il s'achève ou
/// échoue. Un doigt qui bouge de plus de 10 points avant la fin de l'appui
/// fait échouer le geste, et le glissé revient à la `ScrollView`.
@available(iOS 18.0, *)
private struct HoldToScrubGesture: UIGestureRecognizerRepresentable {
    let onChange: (CGPoint?) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = ChartReadout.holdDuration
        recognizer.allowableMovement = 10
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChange(context.converter.localLocation)
        default:
            onChange(nil)
        }
    }
}
#endif

/// Un point survolable d'une série datée.
struct HoverPoint: Equatable {
    let date: Date
    let value: Double
}

/// Choix du point à lire pour une position donnée, commun au survol (macOS)
/// et au toucher (iOS).
enum ChartReadout {
    /// iOS : durée de l'appui qui ouvre la lecture, avant de glisser.
    static let holdDuration: Double = 0.3

    /// Le point le plus proche de `date` dans le temps ; à égalité, le plus
    /// ancien. `nil` si la série est vide.
    static func nearest(to date: Date, in points: [HoverPoint]) -> HoverPoint? {
        points.min { a, b in
            let da = abs(a.date.timeIntervalSince(date))
            let db = abs(b.date.timeIntervalSince(date))
            return da != db ? da < db : a.date < b.date
        }
    }
}

/// Lecture d'une valeur sur un graphique : un trait vertical, un point sur la
/// courbe et une bulle « date · valeur ». Au survol sur macOS, au toucher sur
/// iOS. À poser sur un `Chart` dont l'axe X est une `Date`.
private struct ChartReadoutModifier: ViewModifier {
    let points: [HoverPoint]
    let tint: Color
    let format: (Double) -> String
    let dateFormat: (Date) -> String

    @State private var selected: HoverPoint?
#if os(iOS)
    @State private var selectedDate: Date?
#endif

    @ViewBuilder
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
                                    selected = nil
                                    return
                                }
                                selected = ChartReadout.nearest(to: date, in: points)
                            case .ended:
                                selected = nil
                            }
                        }
                    decoration(proxy: proxy, plot: plot)
                }
            }
        }
#else
        if #available(iOS 18.0, *) {
            // Appui maintenu, puis glissé (le geste de Santé et de Bourse).
            // Le geste de sélection par défaut de `chartXSelection`, comme un
            // `chartGesture` SwiftUI (appui puis `DragGesture`), capturait un
            // glissé vertical parti du graphique : vu en tests d'interface,
            // l'écran ne défilait plus. Un `UILongPressGestureRecognizer`
            // échoue dès que le doigt bouge avant la fin de l'appui et laisse
            // alors le défilement à la `ScrollView`. Jamais de lecture sur un
            // simple toucher.
            content
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        if let anchor = proxy.plotFrame {
                            let plot = geo[anchor]
                            Rectangle()
                                .fill(.clear)
                                .contentShape(Rectangle())
                                .gesture(HoldToScrubGesture { location in
                                    guard let location else {
                                        selectedDate = nil
                                        return
                                    }
                                    let x = min(max(location.x - plot.minX, 0), plot.width)
                                    selectedDate = proxy.value(atX: x)
                                })
                            decoration(proxy: proxy, plot: plot)
                        }
                    }
                }
                .onChange(of: selectedDate) { _, date in select(date) }
                // Un cran à chaque nouveau point lu sous le doigt, comme Santé
                // et Bourse ; rien quand le doigt se lève.
                .sensoryFeedback(.selection, trigger: selected) { old, new in new != nil && new != old }
        } else {
            content
                .chartXSelection(value: $selectedDate)
                .onChange(of: selectedDate) { _, date in select(date) }
                .sensoryFeedback(.selection, trigger: selected) { old, new in new != nil && new != old }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        if let anchor = proxy.plotFrame {
                            decoration(proxy: proxy, plot: geo[anchor])
                        }
                    }
                }
        }
#endif
    }

#if os(iOS)
    private func select(_ date: Date?) {
        selected = date.flatMap { ChartReadout.nearest(to: $0, in: points) }
#if DEBUG
        if ChartReadoutProbe.isEnabled, let selected {
            ChartReadoutProbe.shared.last = "\(dateFormat(selected.date)) \(format(selected.value))"
        }
#endif
    }
#endif

    @ViewBuilder
    private func decoration(proxy: ChartProxy, plot: CGRect) -> some View {
        if let selected,
           let x = proxy.position(forX: selected.date),
           let y = proxy.position(forY: selected.value) {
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
            readout(for: selected)
                .fixedSize()
                .position(x: min(max(px, plot.minX + 60), plot.maxX - 60), y: plot.minY + 14)
        }
    }

    private func readout(for point: HoverPoint) -> some View {
        HStack(spacing: 6) {
            Text(dateFormat(point.date)).foregroundStyle(HCColor.secondaryText)
            Text(format(point.value)).fontWeight(.semibold).monospacedDigit()
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(HCColor.cardStroke))
    }
}

extension View {
    /// Lecture d'une valeur d'une série datée : survol sur macOS, toucher sur iOS.
    ///
    /// Pour VoiceOver, la même série devient un graphique audio
    /// (`accessibilityChartDescriptor`) dont le résumé — période, minimum,
    /// maximum, dernière valeur, sens — vient de `ChartSummary`. Les marques
    /// restent explorables une à une.
    func chartReadout(points: [HoverPoint], tint: Color,
                      accessibilityTitle: String = "Graphique",
                      dateFormat: @escaping (Date) -> String = HCFormat.shortDate,
                      format: @escaping (Double) -> String) -> some View {
        modifier(ChartReadoutModifier(points: points, tint: tint, format: format, dateFormat: dateFormat))
            .accessibilityChartDescriptor(SeriesChartDescriptor(title: accessibilityTitle, points: points,
                                                                format: format, dateFormat: dateFormat))
            // Le graphique reste un conteneur (ses marques gardent leur
            // libellé) mais porte lui-même son nom et le résumé de la série.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityTitle)
            .accessibilityValue(ChartSummary.text(points: points, format: format, dateFormat: dateFormat))
    }

    /// Alias conservé pour les sites d'appel macOS.
    func chartHoverReadout(points: [HoverPoint], tint: Color,
                           accessibilityTitle: String = "Graphique",
                           dateFormat: @escaping (Date) -> String = HCFormat.shortDate,
                           format: @escaping (Double) -> String) -> some View {
        chartReadout(points: points, tint: tint, accessibilityTitle: accessibilityTitle,
                     dateFormat: dateFormat, format: format)
    }
}

#if DEBUG && os(iOS)
/// Tests d'interface : la bulle de lecture disparaît avec le doigt, et
/// XCUITest ne sait rien vérifier pendant un geste. Sous `HC_UITEST_READOUT`,
/// la dernière lecture reste exposée par `ChartReadoutProbeView`, posée à la
/// racine de l'app (dans le graphique, l'arbre d'accessibilité de Swift
/// Charts la masquerait). Rien de cela en Release, ni hors tests en DEBUG.
@MainActor
final class ChartReadoutProbe: ObservableObject {
    static let shared = ChartReadoutProbe()
    static let isEnabled = ProcessInfo.processInfo.environment["HC_UITEST_READOUT"] != nil
    @Published var last: String?
}

/// La dernière lecture, invisible, identifiée `chart.lastReadout`.
struct ChartReadoutProbeView: View {
    @ObservedObject private var probe = ChartReadoutProbe.shared

    var body: some View {
        if ChartReadoutProbe.isEnabled, let last = probe.last {
            Text(last)
                .font(.system(size: 1))
                .foregroundStyle(.clear)
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityIdentifier("chart.lastReadout")
        }
    }
}
#endif

/// Bandeau min · moyenne · max d'une série, sous un graphique.
struct SeriesStatsStrip: View {
    let values: [Double]
    let unit: String
    var precision: Int = 1

    var body: some View {
        if let min = values.min(), let max = values.max(), !values.isEmpty {
            let mean = values.reduce(0, +) / Double(values.count)
#if os(macOS)
            HStack(spacing: HCSpacing.xl) {
                stat("Min", min)
                stat("Moyenne", mean)
                stat("Max", max)
                Spacer(minLength: 0)
            }
#else
            // Sur un iPhone, « ml/kg/min » ne tient pas trois fois sur une
            // ligne : chaque libellé passe alors au-dessus de sa valeur, en
            // trois colonnes égales.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: HCSpacing.xl) {
                    stat("Min", min).fixedSize()
                    stat("Moyenne", mean).fixedSize()
                    stat("Max", max).fixedSize()
                    Spacer(minLength: 0)
                }
                HStack(alignment: .top, spacing: HCSpacing.md) {
                    column("Min", min)
                    column("Moyenne", mean)
                    column("Max", max)
                }
            }
#endif
        }
    }

#if !os(macOS)
    private func column(_ label: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hcEyebrow().lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.formatted(.number.precision(.fractionLength(0...precision))))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                if !unit.isEmpty {
                    // L'unité cède la première : la colonne garde son tiers
                    // de carte, quelle que soit la longueur de « ml/kg/min ».
                    Text(unit).font(.caption).foregroundStyle(HCColor.secondaryText)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
#endif

    private func stat(_ label: String, _ value: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(label).hcEyebrow()
            Text(value.formatted(.number.precision(.fractionLength(0...precision))))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
            if !unit.isEmpty {
                Text(unit).font(.caption).foregroundStyle(HCColor.secondaryText)
            }
        }
    }
}
