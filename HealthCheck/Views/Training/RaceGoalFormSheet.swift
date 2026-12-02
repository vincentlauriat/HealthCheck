import SwiftUI

/// Le formulaire d'une course, en feuille : création d'un objectif, ajout
/// d'une course à la saison, ou modification d'une course existante — le
/// formulaire est alors prérempli et « Enregistrer » remplace « Créer ».
struct RaceGoalFormSheet: View {
    @ObservedObject var viewModel: TrainingViewModel
    /// Course en cours de modification ; `nil` pour en créer une.
    let editingGoal: RaceGoal?

    @Environment(\.dismiss) private var dismiss

    @State private var goalName = ""
    @State private var goalRaceDate = Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()
    @State private var goalDistanceText = ""
    @State private var goalClimbText = ""
    @State private var goalPriority: RaceGoal.Priority = .main
    @State private var goalOverrideText = ""
    @State private var goalWantsTargetTime = false
    @State private var goalTargetTimeText = ""
    /// Le préremplissage se fait à l'apparition, une seule fois : la
    /// feuille est recréée à chaque présentation, et un `@State` ne se
    /// renseigne pas depuis `init` sans contourner son stockage.
    @State private var hasPrefilled = false
    /// L'erreur reste dans la feuille : la fermer sur un échec perdrait la
    /// saisie, alors que l'écran parent ne peut afficher une alerte tant
    /// qu'une feuille le recouvre.
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Nom de la course", text: $goalName)
                    DatePicker("Date de la course", selection: $goalRaceDate,
                               in: Calendar.current.startOfDay(for: Date())...,
                               displayedComponents: .date)
                    TextField("Distance (km)", text: $goalDistanceText)
                    TextField("Dénivelé positif (m)", text: $goalClimbText)
                }

                Section {
                    Picker("Place dans la saison", selection: $goalPriority) {
                        Text("Course principale").tag(RaceGoal.Priority.main)
                        Text("Course de préparation").tag(RaceGoal.Priority.tuneUp)
                    }
                    .pickerStyle(.segmented)
                    helper(goalPriority == .main
                           ? "Le plan prépare cette course : montée, pic et affûtage sont calés sur elle."
                           : "Elle s'insère dans le plan de la course principale : elle remplace la sortie longue de sa semaine.")
                }

                if goalPriority == .main {
                    Section {
                        TextField("Plafond hebdomadaire (km, facultatif)", text: $goalOverrideText)
                        helper("Vide : calculé sur la course et votre niveau. Rempli : appliqué tel quel, "
                               + "même au-dessus du calcul — le suivi de charge vous dira ce qu'il en pense.")
                    }

                    Section {
                        Toggle("Viser un temps", isOn: $goalWantsTargetTime)
                        if goalWantsTargetTime {
                            TextField("Temps visé (h:mm, par exemple 1:45)", text: $goalTargetTimeText)
                            if !goalTargetTimeText.isEmpty && parsedTargetTimeMinutes == nil {
                                Text("Temps illisible : écrivez par exemple 1:45, 1h45 ou 95.")
                                    .font(.caption).foregroundStyle(HCColor.caution)
                            }
                        }
                        helper(goalWantsTargetTime
                               ? "Le plan ajoute des allures cibles, calculées sur vos meilleurs efforts récents — "
                                 + "pas sur le temps visé : on s'entraîne au niveau qu'on a."
                               : "Sans temps visé, l'objectif est de finir à l'aise : le plan ne donne que des zones cardiaques.")
                    }
                }

                if editingGoal != nil {
                    Section {
                        helper("Modifier une course garde sa date de création : la montée déjà courue reste acquise, "
                               + "seules les semaines à venir suivent les nouveaux réglages.")
                    }
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(editingGoal == nil ? "Créer" : "Enregistrer") { saveGoalForm() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canCreateGoal)
            }
            .padding(HCSpacing.lg)
        }
        .navigationTitle(formTitle)
        .frame(width: 480)
        .frame(minHeight: 520)
        .onAppear(perform: prefillIfNeeded)
        .alert("Erreur", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func helper(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(HCColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Lecture des champs

    private var parsedDistanceKm: Double {
        Double(goalDistanceText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var parsedClimbM: Double {
        Double(goalClimbText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var parsedOverrideKm: Double? {
        Double(goalOverrideText.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
    }

    private var parsedTargetTimeMinutes: Double? {
        PaceEngine.minutes(fromDurationText: goalTargetTimeText)
    }

    private var formTitle: String {
        if editingGoal != nil { return "Modifier la course" }
        return viewModel.goal == nil ? "Créer un objectif" : "Ajouter une course"
    }

    private var canCreateGoal: Bool {
        !goalName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && parsedDistanceKm > 0
            && goalRaceDate >= Calendar.current.startOfDay(for: Date())
            && (!(goalPriority == .main && goalWantsTargetTime) || parsedTargetTimeMinutes != nil)
    }

    /// Le temps visé ne vaut que pour une course principale : c'est elle que
    /// le plan prépare, et une course de préparation se court à la sensation.
    private var formTargetTime: Double? {
        goalPriority == .main && goalWantsTargetTime ? parsedTargetTimeMinutes : nil
    }

    // MARK: - Actions

    /// Préremplit le formulaire avec la course, qui sera modifiée sur place.
    private func prefillIfNeeded() {
        guard !hasPrefilled else { return }
        hasPrefilled = true
        guard let race = editingGoal else { return }
        let decimal = FloatingPointFormatStyle<Double>(locale: .current)
            .precision(.fractionLength(0...1)).grouping(.never)
        goalName = race.name
        goalRaceDate = race.raceDate
        goalDistanceText = race.distanceKm.formatted(decimal)
        goalClimbText = race.elevationGainM > 0 ? "\(Int(race.elevationGainM.rounded()))" : ""
        goalOverrideText = race.peakWeeklyKmOverride.map { $0.formatted(decimal) } ?? ""
        goalPriority = race.priority
        goalWantsTargetTime = race.objective == .targetTime
        goalTargetTimeText = race.targetTimeMinutes.map(PaceEngine.durationFieldText(minutes:)) ?? ""
    }

    private func saveGoalForm() {
        let name = goalName.trimmingCharacters(in: .whitespacesAndNewlines)
        let override = goalPriority == .main ? parsedOverrideKm : nil
        do {
            if let race = editingGoal {
                try viewModel.updateGoal(id: race.id, name: name, raceDate: goalRaceDate,
                                         distanceKm: parsedDistanceKm, elevationGainM: parsedClimbM,
                                         priority: goalPriority, peakWeeklyKmOverride: override,
                                         targetTimeMinutes: formTargetTime)
            } else {
                try viewModel.createGoal(name: name, raceDate: goalRaceDate, distanceKm: parsedDistanceKm,
                                         elevationGainM: parsedClimbM, priority: goalPriority,
                                         peakWeeklyKmOverride: override,
                                         targetTimeMinutes: formTargetTime)
            }
            try viewModel.load()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
