import SwiftUI

/// Feuille de création d'un objectif de poids : un poids cible et une date.
/// La validation se fait ici ; l'enregistrement et l'erreur éventuelle
/// restent du ressort de l'écran Corps, qui possède le modèle.
struct WeightGoalSheet: View {
    let onCreate: (_ targetWeightKg: Double, _ targetDate: Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var goalWeightText = ""
    @State private var goalTargetDate = Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    TextField("Poids cible (kg)", text: $goalWeightText)
                    DatePicker("Date cible", selection: $goalTargetDate, in: Date()...,
                               displayedComponents: .date)
                } header: {
                    Text("Définir un objectif de poids")
                } footer: {
                    Text("La trajectoire compare le rythme de vos pesées au rythme qu'il faudrait tenir d'ici la date cible.")
                        .foregroundStyle(HCColor.secondaryText)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Créer") {
                    onCreate(parsedGoalWeightKg, goalTargetDate)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!canCreateWeightGoal)
            }
            .padding(HCSpacing.lg)
        }
        .frame(width: 420)
    }

    /// La virgule du clavier français vaut un point décimal.
    private var parsedGoalWeightKg: Double {
        Double(goalWeightText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var canCreateWeightGoal: Bool {
        parsedGoalWeightKg > 0 && goalTargetDate > Date()
    }
}

#Preview("Objectif de poids") {
    WeightGoalSheet { _, _ in }
}
