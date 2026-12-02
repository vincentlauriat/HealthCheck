import SwiftUI

/// Identité visuelle d'une métrique de santé : libellé, unité, symbole, teinte.
/// Partagé entre le dashboard (cartes) et les tendances (graphiques) pour que
/// chaque métrique garde la même couleur partout dans l'app.
struct MetricStyle {
    let title: String
    let unit: String
    let systemImage: String
    let tint: Color

    static let steps = MetricStyle(title: "Pas", unit: "", systemImage: "figure.walk", tint: HCColor.Metric.orange)
    static let distance = MetricStyle(title: "Distance", unit: "km", systemImage: "location.fill", tint: HCColor.Metric.teal)
    static let activeEnergy = MetricStyle(title: "Calories actives", unit: "kcal", systemImage: "flame.fill", tint: HCColor.Metric.red)
    static let exercise = MetricStyle(title: "Exercice", unit: "min", systemImage: "figure.run", tint: HCColor.Metric.green)
    static let restingHeartRate = MetricStyle(title: "FC repos", unit: "bpm", systemImage: "heart.fill", tint: HCColor.Metric.pink)
    static let weight = MetricStyle(title: "Poids", unit: "kg", systemImage: "scalemass.fill", tint: HCColor.Metric.purple)
    static let vo2Max = MetricStyle(title: "VO₂max", unit: "ml/kg/min", systemImage: "lungs.fill", tint: HCColor.Metric.mint)
    static let sleep = MetricStyle(title: "Sommeil", unit: "h/nuit", systemImage: "moon.zzz.fill", tint: HCColor.Metric.indigo)
    static let bodyFat = MetricStyle(title: "Masse grasse", unit: "kg", systemImage: "chart.pie.fill", tint: HCColor.Metric.magenta)
    static let leanMass = MetricStyle(title: "Masse maigre", unit: "kg", systemImage: "figure.arms.open", tint: HCColor.Metric.cyan)
    static let bmi = MetricStyle(title: "IMC", unit: "", systemImage: "gauge.with.needle", tint: HCColor.Metric.brown)
    static let acuteLoad = MetricStyle(title: "Charge aiguë (7 j)", unit: "km", systemImage: "bolt.heart.fill", tint: HCColor.Metric.orange)
    static let chronicLoad = MetricStyle(title: "Charge chronique (4 sem)", unit: "km/sem", systemImage: "chart.bar.fill", tint: HCColor.Metric.blue)
    static let loadRatio = MetricStyle(title: "Ratio ACWR", unit: "", systemImage: "gauge.with.needle", tint: HCColor.Metric.purple)

    /// Chaque style partagé, pour les tests de contraste.
    static let all: [MetricStyle] = [
        steps, distance, activeEnergy, exercise, restingHeartRate, weight, vo2Max, sleep,
        bodyFat, leanMass, bmi, acuteLoad, chronicLoad, loadRatio,
    ]
}
