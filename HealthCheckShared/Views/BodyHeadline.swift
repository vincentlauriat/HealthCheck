import Foundation

/// La phrase en tête de l'écran Corps, sur le Mac comme sur l'iPhone.
///
/// La direction et le chiffre qui la justifie viennent de la même mesure :
/// la tendance (`WeightEngine.trend`, moyennes de deux fenêtres de 14 jours)
/// et son rythme hebdomadaire. Le delta sur 30 jours (première contre
/// dernière moyenne journalière) se lit ailleurs ; accolé à la tendance, il
/// la contredisait parfois — « poids en hausse : −0,4 kg sur 30 jours ».
enum BodyHeadline {
    static func text(weightKg: Double, trend: WeightTrend?, delta30dKg: Double?) -> String {
        let weight = weightKg.formatted(.number.precision(.fractionLength(1))) + " kg"
        if let trend {
            switch trend.direction {
            case .stable:
                return "\(weight), poids stable sur 4 semaines."
            case .gaining, .losing:
                let label = trend.direction == .gaining ? "poids en hausse" : "poids en baisse"
                return "\(weight), \(label) : \(signedKg(trend.weeklyRateKg, precision: 2)) par semaine."
            }
        }
        if let delta30dKg {
            return "\(weight) : \(signedKg(delta30dKg, precision: 1)) sur 30 jours."
        }
        return "\(weight) à la dernière pesée."
    }

    /// « +0,13 kg », « −0,8 kg » — le vrai signe moins, pas un tiret. Une
    /// valeur que l'arrondi ramène à zéro s'écrit « 0,0 kg », sans signe.
    static func signedKg(_ delta: Double, precision: Int) -> String {
        let magnitude = abs(delta).formatted(.number.precision(.fractionLength(precision))) + " kg"
        let scale = pow(10, Double(precision))
        guard (abs(delta) * scale).rounded() > 0 else { return magnitude }
        return (delta > 0 ? "+" : "−") + magnitude
    }
}
