import Accessibility
import Foundation
import SwiftUI

/// Ce que VoiceOver dit d'une série datée, à la place du parcours point par
/// point : la période, l'extrême bas, l'extrême haut, la dernière valeur et
/// le sens de l'évolution. Pur : les formats sont passés en paramètres.
enum ChartSummary {
    enum Trend: Equatable { case rising, falling, stable }

    /// Écart relatif entre la première et la dernière valeur en deçà duquel
    /// la série est dite stable.
    static let stableThreshold = 0.03

    static func trend(of points: [HoverPoint]) -> Trend? {
        let ordered = points.sorted { $0.date < $1.date }
        guard let first = ordered.first, let last = ordered.last, ordered.count > 1 else { return nil }
        let scale = max(abs(first.value), abs(last.value), .ulpOfOne)
        let change = (last.value - first.value) / scale
        if abs(change) < stableThreshold { return .stable }
        return change > 0 ? .rising : .falling
    }

    /// « Du 1 nov. au 30 nov. Minimum 52 bpm le 3 nov., maximum 60 bpm le
    /// 12 nov. Dernière valeur 54 bpm, en hausse sur la période. » ; « Aucune
    /// donnée. » pour une série vide.
    static func text(points: [HoverPoint],
                     format: (Double) -> String,
                     dateFormat: (Date) -> String) -> String {
        let ordered = points.sorted { $0.date < $1.date }
        guard let first = ordered.first, let last = ordered.last else { return "Aucune donnée." }
        if ordered.count == 1 {
            return "Une seule valeur : \(format(first.value)) le \(dateFormat(first.date))."
        }
        // À égalité, le premier atteint : c'est lui qu'on cherche du doigt.
        let minimum = ordered.min { $0.value < $1.value }!
        let maximum = ordered.max { $0.value < $1.value }!
        var sentences = [
            "Du \(dateFormat(first.date)) au \(dateFormat(last.date)).",
            "Minimum \(format(minimum.value)) le \(dateFormat(minimum.date)), maximum \(format(maximum.value)) le \(dateFormat(maximum.date)).",
        ]
        let latest = "Dernière valeur \(format(last.value))"
        switch trend(of: ordered) {
        case .rising: sentences.append("\(latest), en hausse sur la période.")
        case .falling: sentences.append("\(latest), en baisse sur la période.")
        case .stable, nil: sentences.append("\(latest), stable sur la période.")
        }
        return sentences.joined(separator: " ")
    }
}

extension ChartSummary {
    /// Un nuage de points se lit d'un bloc : « Nuage de 120 points :
    /// FC repos (bpm) en fonction de Sommeil (h). » ; VoiceOver n'a pas à
    /// parcourir les 120 points un à un.
    static func scatterLabel(pointCount: Int, xLabel: String, yLabel: String) -> String {
        let points = pointCount == 1 ? "1 point" : "\(pointCount) points"
        return "Nuage de \(points) : \(yLabel) en fonction de \(xLabel)."
    }
}

/// Graphique audio d'une série datée (rotor VoiceOver « Graphique audio »).
struct SeriesChartDescriptor: AXChartDescriptorRepresentable {
    let title: String
    let points: [HoverPoint]
    let format: (Double) -> String
    let dateFormat: (Date) -> String

    func makeChartDescriptor() -> AXChartDescriptor {
        let ordered = points.sorted { $0.date < $1.date }
        let times = ordered.map { $0.date.timeIntervalSinceReferenceDate }
        let values = ordered.map(\.value)
        let xRange = (times.min() ?? 0)...(max(times.max() ?? 1, (times.min() ?? 0) + 1))
        let yLow = values.min() ?? 0
        let yRange = yLow...max(values.max() ?? 1, yLow + 1)
        let dateFormat = self.dateFormat
        let format = self.format
        let xAxis = AXNumericDataAxisDescriptor(title: "Date", range: xRange, gridlinePositions: []) {
            dateFormat(Date(timeIntervalSinceReferenceDate: $0))
        }
        let yAxis = AXNumericDataAxisDescriptor(title: "Valeur", range: yRange, gridlinePositions: []) {
            format($0)
        }
        let series = AXDataSeriesDescriptor(
            name: title, isContinuous: true,
            dataPoints: ordered.map { AXDataPoint(x: $0.date.timeIntervalSinceReferenceDate, y: $0.value) })
        return AXChartDescriptor(title: title,
                                 summary: ChartSummary.text(points: ordered, format: format, dateFormat: dateFormat),
                                 xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series])
    }
}
