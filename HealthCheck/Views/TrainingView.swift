import SwiftUI
import Charts

struct TrainingView: View {
    @ObservedObject var viewModel: TrainingViewModel

    @State private var goalName = ""
    @State private var goalRaceDate = Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()
    @State private var goalDistanceText = ""
    @State private var goalClimbText = ""
    @State private var goalPriority: RaceGoal.Priority = .main
    @State private var goalOverrideText = ""
    @State private var showingAddRace = false
    @State private var goalPendingDeletion: RaceGoal?
    /// Course en cours de modification : le formulaire est alors prérempli
    /// et « Enregistrer » remplace « Créer ».
    @State private var editingGoalID: String?
    @State private var goalWantsTargetTime = false
    @State private var goalTargetTimeText = ""
    /// Semaines dépliées (à venir comme passées), par lundi.
    @State private var expandedWeeks: Set<Date> = []

    @State private var errorMessage: String?
    @State private var showingDeleteConfirmation = false
    @State private var showingPlanExplainer = false
    /// « Pourquoi ? » déplié, par séance (`lundi-index`).
    @State private var expandedRationale: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let goal = viewModel.goal, let plan = viewModel.plan {
                    goalCard(goal: goal, plan: plan)
                    if let guide = viewModel.paceGuide {
                        paceGuideSection(guide, goal: goal)
                    } else if goal.objective == .targetTime {
                        paceUnavailableNote
                    }
                    seasonSection(activeGoal: goal)
                    planOverviewSection(plan)
                    if let progress = viewModel.progress {
                        thisWeekSection(progress, monday: TrainingPlanner.monday(of: Date(), calendar: .current),
                                        hrMax: plan.hrMax)
                    }
                    if let assessment = viewModel.assessment {
                        loadSection(assessment)
                    }
                    if let vo2Status = viewModel.vo2MaxStatus {
                        vo2MaxSection(vo2Status)
                    }
                    upcomingWeeksSection(plan)
                    pastWeeksSection(hrMax: plan.hrMax)
                    deleteSection
                } else {
                    emptyState
                    if let assessment = viewModel.assessment {
                        loadSection(assessment)
                    }
                    if let vo2Status = viewModel.vo2MaxStatus {
                        vo2MaxSection(vo2Status)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .alert("Erreur", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Supprimer cet objectif ?", isPresented: $showingDeleteConfirmation,
                            titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { deleteGoal() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le plan associé disparaîtra. Cette action est irréversible.")
        }
        .confirmationDialog("Retirer cette course de la saison ?",
                            isPresented: Binding(get: { goalPendingDeletion != nil },
                                                 set: { if !$0 { goalPendingDeletion = nil } }),
                            titleVisibility: .visible) {
            Button("Retirer", role: .destructive) { deletePendingGoal() }
            Button("Annuler", role: .cancel) { goalPendingDeletion = nil }
        } message: {
            Text("Le plan sera recalculé sans elle.")
        }
    }

    // MARK: - État vide

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 24) {
            ContentUnavailableView(
                "Aucun objectif de course",
                systemImage: "target",
                description: Text("Créez un objectif pour obtenir un plan d'entraînement personnalisé.")
            )
            .frame(maxWidth: .infinity)
            createGoalForm
        }
    }

    private var createGoalForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(formTitle).font(.title2.bold())

            TextField("Nom de la course", text: $goalName)
                .textFieldStyle(.roundedBorder)

            DatePicker("Date de la course", selection: $goalRaceDate,
                       in: Calendar.current.startOfDay(for: Date())...,
                       displayedComponents: .date)

            HStack(spacing: 12) {
                TextField("Distance (km)", text: $goalDistanceText)
                    .textFieldStyle(.roundedBorder)
                TextField("Dénivelé positif (m)", text: $goalClimbText)
                    .textFieldStyle(.roundedBorder)
            }

            Picker("Place dans la saison", selection: $goalPriority) {
                Text("Course principale").tag(RaceGoal.Priority.main)
                Text("Course de préparation").tag(RaceGoal.Priority.tuneUp)
            }
            .pickerStyle(.segmented)
            Text(goalPriority == .main
                 ? "Le plan prépare cette course : montée, pic et affûtage sont calés sur elle."
                 : "Elle s'insère dans le plan de la course principale : elle remplace la sortie longue de sa semaine.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if goalPriority == .main {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Plafond hebdomadaire (km, facultatif)", text: $goalOverrideText)
                        .textFieldStyle(.roundedBorder)
                    Text("Vide : calculé sur la course et votre niveau. Rempli : appliqué tel quel, "
                         + "même au-dessus du calcul — le suivi de charge vous dira ce qu'il en pense.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Viser un temps", isOn: $goalWantsTargetTime)
                    if goalWantsTargetTime {
                        TextField("Temps visé (h:mm, par exemple 1:45)", text: $goalTargetTimeText)
                            .textFieldStyle(.roundedBorder)
                        if !goalTargetTimeText.isEmpty && parsedTargetTimeMinutes == nil {
                            Text("Temps illisible : écrivez par exemple 1:45, 1h45 ou 95.")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    Text(goalWantsTargetTime
                         ? "Le plan ajoute des allures cibles, calculées sur vos meilleurs efforts récents — "
                           + "pas sur le temps visé : on s'entraîne au niveau qu'on a."
                         : "Sans temps visé, l'objectif est de finir à l'aise : le plan ne donne que des zones cardiaques.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if editingGoalID != nil {
                Text("Modifier une course garde sa date de création : la montée déjà courue reste acquise, "
                     + "seules les semaines à venir suivent les nouveaux réglages.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button(editingGoalID == nil ? "Créer" : "Enregistrer") { saveGoalForm() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canCreateGoal)
                if editingGoalID != nil {
                    Button("Annuler") { resetGoalForm() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(20)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
        .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
        .frame(maxWidth: 460)
    }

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
        if editingGoalID != nil { return "Modifier la course" }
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

    private func saveGoalForm() {
        let name = goalName.trimmingCharacters(in: .whitespacesAndNewlines)
        let override = goalPriority == .main ? parsedOverrideKm : nil
        do {
            if let id = editingGoalID {
                try viewModel.updateGoal(id: id, name: name, raceDate: goalRaceDate,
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
            resetGoalForm()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func resetGoalForm() {
        goalName = ""
        goalDistanceText = ""
        goalClimbText = ""
        goalOverrideText = ""
        goalTargetTimeText = ""
        goalWantsTargetTime = false
        goalPriority = .main
        editingGoalID = nil
        showingAddRace = false
    }

    /// Préremplit le formulaire avec la course, qui sera modifiée sur place.
    private func startEditing(_ race: RaceGoal) {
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
        editingGoalID = race.id
        withAnimation(.snappy) { showingAddRace = true }
    }

    private func deleteGoal() {
        do {
            try viewModel.deleteActiveGoal()
            try viewModel.load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deletePendingGoal() {
        guard let goal = goalPendingDeletion else { return }
        goalPendingDeletion = nil
        do {
            try viewModel.deleteGoal(id: goal.id)
            try viewModel.load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Saison

    /// La saison : chaque course à venir avec sa place, et ce que le plan
    /// en fait. C'est ici qu'on ajoute une course, même quand un objectif
    /// existe déjà — la v1 n'offrait le formulaire qu'à l'écran vide.
    @ViewBuilder
    private func seasonSection(activeGoal: RaceGoal) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Saison").font(.title2.bold())
                Spacer()
                Button {
                    withAnimation(.snappy) {
                        if showingAddRace { resetGoalForm() } else { showingAddRace = true }
                    }
                } label: {
                    Label(showingAddRace ? "Fermer" : "Ajouter une course",
                          systemImage: showingAddRace ? "xmark" : "plus")
                }
                .buttonStyle(.bordered)
            }
            VStack(spacing: 8) {
                ForEach(viewModel.upcomingGoals, id: \.id) { race in
                    seasonRow(race, activeGoal: activeGoal)
                }
            }
            if showingAddRace {
                createGoalForm
            }
        }
    }

    @ViewBuilder
    private func seasonRow(_ race: RaceGoal, activeGoal: RaceGoal) -> some View {
        let isActive = race.id == activeGoal.id
        let inPlan = race.priority == .tuneUp && race.raceDate < activeGoal.raceDate
        HStack(spacing: 14) {
            Image(systemName: isActive ? "flag.checkered" : (race.priority == .main ? "flag" : "figure.run"))
                .font(.body.weight(.semibold))
                .foregroundStyle(isActive ? Color.teal : Color.secondary)
                .frame(width: 30, height: 30)
                .background((isActive ? Color.teal : Color.secondary).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(race.name).font(.callout.weight(.semibold))
                Text(seasonCaption(race, isActive: isActive, inPlan: inPlan))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            statText(race.distanceKm.formatted(.number.precision(.fractionLength(0...1))) + " km",
                     icon: "location.fill")
            if race.elevationGainM > 0 {
                statText("D+ \(Int(race.elevationGainM.rounded())) m", icon: "mountain.2.fill")
            }
            Button {
                startEditing(race)
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("Modifier cette course")
            Button(role: .destructive) {
                goalPendingDeletion = race
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Retirer cette course")
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.4)))
    }

    private func seasonCaption(_ race: RaceGoal, isActive: Bool, inPlan: Bool) -> String {
        var when = raceDateText(race.raceDate)
        if let minutes = race.targetTimeMinutes {
            when += " · objectif " + PaceEngine.durationText(minutes: minutes)
        }
        if isActive { return "Course principale · \(when) · le plan la prépare" }
        if inPlan { return "Préparation · \(when) · intégrée au plan" }
        if race.priority == .main { return "Course principale · \(when) · prochain objectif" }
        return "Préparation · \(when) · après la course principale"
    }

    // MARK: - Objectif actif

    @ViewBuilder
    private func goalCard(goal: RaceGoal, plan: TrainingPlan) -> some View {
        let currentMonday = TrainingPlanner.monday(of: Date(), calendar: .current)
        // Seules les semaines porteuses de cibles sont numérotées : la
        // semaine de clôture n'en est pas une. Si aujourd'hui ne tombe dans
        // aucune d'elles, la ligne est omise plutôt que fausse.
        let targetWeeks = plan.weeks.filter { $0.role != .currentWeekClosing }
        let weekIndex = targetWeeks.firstIndex { $0.monday == currentMonday }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.name).font(.title2.bold())
                    Text(countdownText(to: goal.raceDate))
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.teal)
                }
                Spacer()
            }
            HStack(spacing: 16) {
                statText("\(goal.distanceKm.formatted(.number.precision(.fractionLength(1)))) km", icon: "location.fill")
                statText("D+ \(Int(goal.elevationGainM.rounded())) m", icon: "mountain.2.fill")
                if let minutes = goal.targetTimeMinutes {
                    statText("Objectif " + PaceEngine.durationText(minutes: minutes), icon: "stopwatch")
                }
                if let weekIndex {
                    statText("Semaine \(weekIndex + 1) sur \(targetWeeks.count)", icon: "calendar")
                }
            }
            if plan.isMaintenance {
                Text("Trop tard pour progresser — plan de maintien")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if plan.longestPlannedRunKm < goal.distanceKm {
                Text(honestLimitText(plan: plan, goal: goal))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            planExplainerDisclosure(plan: plan)
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
        .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// La sortie la plus longue du plan comparée à la distance de course :
    /// le chiffre le plus déterminant de l'écran, jusque-là passé sous silence.
    private func honestLimitText(plan: TrainingPlan, goal: RaceGoal) -> String {
        let pct = Int((plan.longestPlannedRunKm / goal.distanceKm * 100).rounded())
        return "Plus longue sortie du plan : "
            + plan.longestPlannedRunKm.formatted(.number.precision(.fractionLength(1)))
            + " km, soit \(pct) % des "
            + goal.distanceKm.formatted(.number.precision(.fractionLength(1)))
            + " km de la course."
    }

    /// « Comment ce plan est construit » — repliée par défaut, pour que la
    /// carte reste aussi compacte qu'aujourd'hui au repos.
    @ViewBuilder
    private func planExplainerDisclosure(plan: TrainingPlan) -> some View {
        Button {
            withAnimation(.snappy) { showingPlanExplainer.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text("Comment ce plan est construit").font(.caption)
                Image(systemName: showingPlanExplainer ? "chevron.up" : "chevron.down").font(.caption2)
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        if showingPlanExplainer {
            Text(planExplainerText(plan: plan))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func planExplainerText(plan: TrainingPlan) -> String {
        // Plan de maintien (spec §5.2) : aucune semaine ne monte, donc la
        // phrase d'arc décrirait quelque chose qui n'existe pas, et
        // « base mesurée / +N % » n'a pas de sens sans rampe.
        if plan.isMaintenance {
            return "Trop tard pour progresser : ce plan entretient votre forme jusqu'à la course sans "
                + "chercher à l'augmenter."
        }

        let rampPercent = Int(((plan.rampFactor - 1) * 100).rounded())
        var text = planArcText(rampWeeks: plan.rampWeekCount, taperWeeks: plan.taperWeekCount)
            + " Le plus gros volume tombe deux semaines avant la course, pas la veille : vous ne "
            + "progressez pas pendant l'effort mais pendant que vous récupérez de l'effort.\n\n"
            + "Base mesurée : "
            + plan.anchorBaseKm.formatted(.number.precision(.fractionLength(1)))
            + " km/semaine. Chaque semaine ajoute au plus \(rampPercent) % à la précédente — le "
            + "garde-fou principal contre la blessure : le corps s'adapte en semaines, les tendons et "
            + "les os en mois."
        if plan.rampFactor == TrainingPlanner.comebackRampFactor {
            text += " Ce rythme un peu plus soutenu est celui d'une reprise : votre base est sous la "
                + "distance de course."
        }
        if plan.recoveryWeekCount > 0 {
            text += "\n\nToutes les trois semaines de montée, une semaine allégée (−30 %) laisse le corps "
                + "assimiler : \(plan.recoveryWeekCount) dans ce plan. La montée reprend ensuite là où elle "
                + "s'était arrêtée."
        }
        let races = plan.tuneUpRaces
        if !races.isEmpty {
            text += "\n\nCourses de préparation intégrées : " + races.map(\.name).joined(separator: ", ")
                + ". Chacune remplace la sortie longue de sa semaine ; après une course de 15 km-effort "
                + "ou plus, la semaine suivante est allégée."
        }
        let cap = plan.volumeCapKm.formatted(.number.precision(.fractionLength(1)))
        if plan.isVolumeCapOverridden {
            text += "\n\nPlafond de volume : \(cap) km/semaine, votre choix — appliqué tel quel."
        } else {
            let effort = plan.goal.effortKm.formatted(.number.precision(.fractionLength(1)))
            text += "\n\nPlafond de volume : \(cap) km/semaine, 1,5 fois les \(effort) km-effort de la "
                + "course (distance + 1 km par 100 m de D+), jamais sous votre base actuelle."
        }
        return text
    }

    /// « Trois semaines qui montent, deux qui redescendent. » — dérivée du
    /// plan plutôt que figée : la longueur de l'arc de montée dépend de la
    /// distance à la course (spec `peakIndex = mondays.count - 3`), un plan
    /// à cinq semaines et un plan à onze semaines n'ont pas le même compte.
    private func planArcText(rampWeeks: Int, taperWeeks: Int) -> String {
        let up = rampWeeks == 1
            ? "Une semaine qui monte"
            : "\(TrainingView.capitalizedFirst(TrainingView.frenchWeekCount(rampWeeks))) semaines qui montent"
        let down = taperWeeks == 1
            ? "une qui redescend"
            : "\(TrainingView.frenchWeekCount(taperWeeks)) qui redescendent"
        return "\(up), \(down)."
    }

    /// Nombre d'une semaine en toutes lettres, accordé au féminin (accorde
    /// avec « semaine(s) »). Retombe sur le chiffre au-delà de la table :
    /// un plan ne dépasse jamais quelques dizaines de semaines, mais mieux
    /// vaut un chiffre correct qu'un mot halluciné sur un cas extrême.
    private static func frenchWeekCount(_ n: Int) -> String {
        let words = ["zéro", "une", "deux", "trois", "quatre", "cinq", "six", "sept",
                     "huit", "neuf", "dix", "onze", "douze", "treize", "quatorze",
                     "quinze", "seize", "dix-sept", "dix-huit", "dix-neuf", "vingt"]
        return n >= 0 && n < words.count ? words[n] : "\(n)"
    }

    private static func capitalizedFirst(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.uppercased() + s.dropFirst()
    }

    private func raceDateText(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR")))
    }

    private func countdownText(to raceDate: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day],
            from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: raceDate)).day ?? 0
        return "J\u{2212}\(days)"
    }

    // MARK: - Allures

    @ViewBuilder
    private func paceGuideSection(_ guide: PaceGuide, goal: RaceGoal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Allures").font(.title2.bold())
            HStack(alignment: .firstTextBaseline, spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Temps visé").font(.caption).foregroundStyle(.secondary)
                    Text(PaceEngine.durationText(minutes: guide.targetRaceMinutes))
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prévu aujourd'hui").font(.caption).foregroundStyle(.secondary)
                    Text(PaceEngine.durationText(minutes: guide.predictedRaceMinutes))
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Allure de course").font(.caption).foregroundStyle(.secondary)
                    Text(PaceEngine.paceText(minutesPerKm: guide.targetRacePacePerKm) + " /km")
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                Spacer()
                verdictBadge(guide.verdict)
            }
            Text(verdictText(guide))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Text(referenceText(guide))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
    }

    private var paceUnavailableNote: some View {
        Label("Pas encore d'allures : aucune sortie mesurée d'au moins 3 km dans les 90 derniers jours. "
              + "Le plan reste en zones cardiaques en attendant.",
              systemImage: "stopwatch")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func verdictBadge(_ verdict: PaceVerdict) -> some View {
        let text: String
        let color: Color
        switch verdict {
        case .ambitious: text = "Ambitieux"; color = .orange
        case .realistic: text = "Réaliste"; color = .green
        case .comfortable: text = "Avec de la marge"; color = .teal
        }
        return Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func verdictText(_ guide: PaceGuide) -> String {
        let gap = abs(guide.targetRaceMinutes - guide.predictedRaceMinutes)
        let gapText = PaceEngine.durationText(minutes: gap)
        switch guide.verdict {
        case .ambitious:
            return "Votre temps visé est \(gapText) plus rapide que ce que vos efforts récents laissent prévoir. "
                + "C'est possible avec la préparation, mais les allures ci-dessous restent celles de votre niveau "
                + "actuel : les forcer pour coller à l'objectif, c'est le meilleur moyen de se blesser."
        case .realistic:
            return "Votre temps visé correspond à votre niveau actuel. Suivez les allures des séances, "
                + "la progression du plan fera le reste."
        case .comfortable:
            return "Vos efforts récents laissent prévoir \(gapText) de mieux que votre objectif. "
                + "De la marge : partez prudemment, et gardez de la réserve pour la fin."
        }
    }

    private func referenceText(_ guide: PaceGuide) -> String {
        let ref = guide.reference
        var text = "Référence : votre meilleure sortie des 90 derniers jours, "
            + ref.sourceDistanceKm.formatted(.number.precision(.fractionLength(1))) + " km"
        if let climb = ref.sourceClimbM, climb > 0 {
            text += " et \(Int(climb.rounded())) m de D+"
        }
        text += " le " + ref.sourceDate.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR")))
            + ", soit un 10 km plat en " + PaceEngine.durationText(minutes: ref.tenKmEffortMinutes)
            + " (formule de Riegel, \(ref.qualifyingRunCount) sorties examinées)."
        if guide.isTrail {
            text += " Course à dénivelé : la prédiction compte 1 km par 100 m de D+, et les allures "
                + "des séances valent pour le plat. En montée, fiez-vous à la fréquence cardiaque."
        }
        return text
    }

    // MARK: - Vue d'ensemble

    /// Volume prévu de chaque semaine, et ce qui a été couru sur les semaines
    /// déjà commencées : toute la préparation d'un coup d'œil.
    @ViewBuilder
    private func planOverviewSection(_ plan: TrainingPlan) -> some View {
        let weeks = plan.weeks.filter { !$0.sessions.isEmpty }
        if weeks.count >= 2 {
            let executed = Dictionary(viewModel.weekReviews.map { ($0.week.monday, $0.progress.executedKm) },
                                      uniquingKeysWith: { first, _ in first })
            let currentMonday = TrainingPlanner.monday(of: Date(), calendar: .current)
            VStack(alignment: .leading, spacing: 12) {
                Text("Vue d'ensemble").font(.title2.bold())
                Chart {
                    ForEach(weeks, id: \.monday) { week in
                        BarMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                y: .value("Km", week.targetKm))
                            .foregroundStyle(by: .value("Série", "Prévu"))
                            .opacity(week.monday < currentMonday ? 0.45 : 1)
                    }
                    ForEach(weeks.filter { executed[$0.monday] != nil }, id: \.monday) { week in
                        PointMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                  y: .value("Km", executed[week.monday] ?? 0))
                            .foregroundStyle(by: .value("Série", "Couru"))
                            .symbolSize(60)
                    }
                    RuleMark(x: .value("Semaine", currentMonday, unit: .weekOfYear))
                        .foregroundStyle(.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Aujourd'hui").font(.caption2).foregroundStyle(.secondary)
                        }
                    ForEach(weeks.filter { $0.tuneUp != nil || $0.role == .raceWeek }, id: \.monday) { week in
                        PointMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                  y: .value("Km", week.targetKm))
                            .symbol { Image(systemName: "flag.fill").font(.caption2).foregroundStyle(.teal) }
                            .annotation(position: .top) {
                                Text(week.tuneUp?.name ?? plan.goal.name)
                                    .font(.caption2).foregroundStyle(.teal).lineLimit(1)
                            }
                    }
                }
                .chartForegroundStyleScale(["Prévu": Color.teal.opacity(0.35), "Couru": Color.teal])
                .chartYAxisLabel("km / semaine")
                .frame(height: 200)
            }
            .padding(16)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
        }
    }

    // MARK: - Cette semaine

    private func thisWeekSection(_ progress: WeekProgress, monday: Date, hrMax: Double) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Cette semaine").font(.title2.bold())
                Spacer()
                Text(weekSummaryText(progress))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            weekSessionsList(progress, monday: monday, hrMax: hrMax)
        }
    }

    /// « 2 séances sur 3 · 18,4 km · D+ 320 m »
    private func weekSummaryText(_ progress: WeekProgress) -> String {
        var text = "\(progress.requiredDoneCount) séance\(progress.requiredDoneCount > 1 ? "s" : "") "
            + "sur \(progress.requiredCount) · "
            + progress.executedKm.formatted(.number.precision(.fractionLength(1))) + " km"
        if let climb = progress.executedClimbM {
            text += " · D+ \(Int(climb.rounded())) m"
        }
        return text
    }

    @ViewBuilder
    private func weekSessionsList(_ progress: WeekProgress, monday: Date, hrMax: Double) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(progress.matched.enumerated()), id: \.offset) { index, matched in
                matchedSessionRow(matched, id: "\(monday.timeIntervalSince1970)-\(index)", hrMax: hrMax)
            }
            ForEach(Array(progress.offPlan.enumerated()), id: \.offset) { _, workout in
                offPlanRow(workout)
            }
        }
    }

    @ViewBuilder
    private func matchedSessionRow(_ matched: MatchedSession, id: String, hrMax: Double) -> some View {
        let isExpanded = expandedRationale == id
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 14) {
                sessionIcon(matched.session.kind, highlighted: matched.isDone)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sessionLabel(matched.session.kind)).font(.callout.weight(.semibold))
                    Text(matched.session.note).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(targetText(matched.session)).font(.callout.monospacedDigit())
                    Text(bpmRangeText(matched.session.hrRange, hrMax: hrMax, kind: matched.session.kind))
                        .font(.caption2).foregroundStyle(.secondary)
                    if let pace = viewModel.paceGuide?.paceRange(for: matched.session.kind) {
                        Text(PaceEngine.paceRangeText(pace))
                            .font(.caption2.monospacedDigit()).foregroundStyle(.teal)
                    }
                }
                doneBadge(isDone: matched.isDone)
            }
            if let run = matched.executed {
                executedLine(run, session: matched.session)
                    .padding(.leading, 44)
            }
            if let check = matched.climbCheck {
                climbCheckLine(check, targetM: matched.session.targetClimbM)
                    .padding(.leading, 44)
            }
            Button {
                withAnimation(.snappy) { expandedRationale = isExpanded ? nil : id }
            } label: {
                Label(isExpanded ? "Masquer" : "Pourquoi ?",
                      systemImage: isExpanded ? "chevron.up" : "questionmark.circle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.leading, 44)
            if isExpanded {
                Text(matched.session.rationale)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 44)
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.4)))
    }

    /// Ce qui a été couru, à côté de ce qui était prévu : jour, distance,
    /// durée, allure, FC moyenne (et sa place dans la zone), D+.
    @ViewBuilder
    private func executedLine(_ run: Workout, session: PlannedSession) -> some View {
        HStack(spacing: 12) {
            Text(run.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)
                .locale(Locale(identifier: "fr_FR"))))
                .font(.caption.weight(.semibold))
            if let km = WorkoutStatsEngine.distanceKilometres(run) {
                statText(km.formatted(.number.precision(.fractionLength(1))) + " km", icon: "location.fill")
            }
            if let minutes = WorkoutStatsEngine.durationMinutes(run) {
                statText(PaceEngine.durationText(minutes: minutes), icon: "clock")
                if let km = WorkoutStatsEngine.distanceKilometres(run), km > 0 {
                    statText(PaceEngine.paceText(minutesPerKm: minutes / km) + " /km", icon: "speedometer")
                }
            }
            if let bpm = viewModel.averageHeartRates[run.startDate] {
                heartRateText(bpm, zone: session.hrRange)
            }
            if let climb = run.elevationAscendedM, climb > 0 {
                statText("D+ \(Int(climb.rounded())) m", icon: "mountain.2.fill")
            }
            Spacer(minLength: 0)
        }
    }

    private func heartRateText(_ bpm: Double, zone: ClosedRange<Double>) -> some View {
        let label: String
        let color: Color
        if bpm > zone.upperBound {
            label = "au-dessus de la zone"; color = .orange
        } else if bpm < zone.lowerBound {
            label = "sous la zone"; color = .secondary
        } else {
            label = "dans la zone"; color = .green
        }
        return HStack(spacing: 4) {
            Image(systemName: "heart.fill").font(.caption2)
            Text("\(Int(bpm.rounded())) bpm · \(label)").font(.caption).monospacedDigit()
        }
        .foregroundStyle(color)
        .help("FC moyenne de la sortie, comparée à la zone prescrite")
    }

    @ViewBuilder
    private func climbCheckLine(_ check: ClimbCheck, targetM: Double) -> some View {
        let target = Int(targetM.rounded())
        switch check {
        case .reached(let measured):
            Label("D+ mesuré \(Int(measured.rounded())) m pour \(target) m prescrits", systemImage: "checkmark.seal.fill")
                .font(.caption).foregroundStyle(.green)
        case .short(let measured):
            Label("D+ mesuré \(Int(measured.rounded())) m pour \(target) m prescrits : parcours trop plat",
                  systemImage: "mountain.2")
                .font(.caption).foregroundStyle(.orange)
        case .unmeasured:
            Label("D+ non mesuré sur cette sortie (\(target) m prescrits)", systemImage: "questionmark.circle")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func sessionIcon(_ kind: SessionKind, highlighted: Bool) -> some View {
        Image(systemName: sessionSymbol(kind))
            .font(.body.weight(.semibold))
            .foregroundStyle(highlighted ? Color.teal : Color.secondary)
            .frame(width: 30, height: 30)
            .background((highlighted ? Color.teal : Color.secondary).opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 8))
    }

    private func sessionSymbol(_ kind: SessionKind) -> String {
        switch kind {
        case .longRun: return "arrow.up.forward"
        case .hills: return "mountain.2.fill"
        case .vo2MaxIntervals: return "bolt.heart.fill"
        case .baseEndurance: return "figure.run"
        case .optionalEasy: return "leaf"
        case .legOpener: return "figure.cooldown"
        case .tuneUpRace: return "flag.checkered"
        }
    }

    @ViewBuilder
    private func offPlanRow(_ workout: Workout) -> some View {
        let label = WorkoutStatsEngine.label(for: workout.activityType)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                Image(systemName: WorkoutStatsEngine.icon(for: label))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                Text(label).font(.callout.weight(.semibold))
                Spacer()
                Text(TrainingPlanner.distanceKm(workout).formatted(.number.precision(.fractionLength(1))) + " km")
                    .font(.callout.monospacedDigit())
                Text("hors plan")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(.secondary.opacity(0.12), in: Capsule())
            }
            HStack(spacing: 12) {
                Text(workout.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)
                    .locale(Locale(identifier: "fr_FR"))))
                    .font(.caption.weight(.semibold))
                if let minutes = WorkoutStatsEngine.durationMinutes(workout) {
                    statText(PaceEngine.durationText(minutes: minutes), icon: "clock")
                }
                if let bpm = viewModel.averageHeartRates[workout.startDate] {
                    statText("\(Int(bpm.rounded())) bpm", icon: "heart.fill")
                }
                if let climb = workout.elevationAscendedM, climb > 0 {
                    statText("D+ \(Int(climb.rounded())) m", icon: "mountain.2.fill")
                }
            }
            .padding(.leading, 44)
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.4)))
    }

    @ViewBuilder
    private func doneBadge(isDone: Bool) -> some View {
        Label(isDone ? "Fait" : "À faire", systemImage: isDone ? "checkmark.circle.fill" : "circle")
            .font(.caption.weight(.semibold))
            .foregroundStyle(isDone ? Color.green : Color.secondary)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background((isDone ? Color.green : Color.secondary).opacity(0.12), in: Capsule())
    }

    private func sessionLabel(_ kind: SessionKind) -> String {
        switch kind {
        case .longRun: return "Sortie longue"
        case .hills: return "Côtes"
        case .vo2MaxIntervals: return "Intervalles VO2max"
        case .baseEndurance: return "Endurance"
        case .optionalEasy: return "Optionnelle"
        case .legOpener: return "Déverrouillage"
        case .tuneUpRace: return "Course"
        }
    }

    private func targetText(_ session: PlannedSession) -> String {
        if session.targetKm > 0 {
            return session.targetKm.formatted(.number.precision(.fractionLength(1))) + " km"
        }
        if let minutes = session.targetMinutes {
            return "\(Int(minutes.rounded())) min"
        }
        return ""
    }

    private func bpmRangeText(_ range: ClosedRange<Double>, hrMax: Double, kind: SessionKind) -> String {
        let low = Int(range.lowerBound.rounded())
        let high = Int(range.upperBound.rounded())
        let pctLow = Int((range.lowerBound / hrMax * 100).rounded())
        let pctHigh = Int((range.upperBound / hrMax * 100).rounded())
        return "\(low)–\(high) bpm · \(pctLow)–\(pctHigh) % FC max · \(intensityLabel(kind))"
    }

    private func intensityLabel(_ kind: SessionKind) -> String {
        switch kind {
        case .longRun: return "endurance"
        case .hills, .vo2MaxIntervals: return "intensité"
        case .baseEndurance, .optionalEasy: return "récupération active"
        case .legOpener: return "réveil"
        case .tuneUpRace: return "course, à votre main"
        }
    }

    // MARK: - Charge

    private func loadSection(_ assessment: LoadAssessment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Charge").font(.title2.bold())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 175, maximum: 260), spacing: 12)], spacing: 12) {
                MetricCard(style: .acuteLoad,
                          value: assessment.acuteKm.formatted(.number.precision(.fractionLength(1))))
                MetricCard(style: .chronicLoad,
                          value: assessment.chronicWeeklyKm.formatted(.number.precision(.fractionLength(1))))
                if let acwr = assessment.acwr {
                    MetricCard(style: .loadRatio, value: acwr.formatted(.number.precision(.fractionLength(2))))
                }
            }
            if !assessment.alerts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(assessment.alerts.enumerated()), id: \.offset) { _, alert in
                        Label(alert.message,
                             systemImage: alert.severity == .warning ? "exclamationmark.triangle.fill" : "info.circle.fill")
                            .font(.callout)
                            .foregroundStyle(alert.severity == .warning ? Color.orange : Color.secondary)
                            // L'alerte d'effondrement tient sur deux phrases —
                            // deux cibles chiffrées et la sortie de secours —
                            // là où les autres en font une : elle doit
                            // s'enrouler, jamais se tronquer.
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
            }
        }
    }

    // MARK: - VO2max

    @ViewBuilder
    private func vo2MaxSection(_ status: VO2MaxStatus) -> some View {
        if let trend = status.trend {
            VStack(alignment: .leading, spacing: 8) {
                Text("VO2max").font(.title2.bold())
                VStack(alignment: .leading, spacing: 2) {
                    Text(vo2VerdictLabel(trend.verdict)).font(.callout.weight(.semibold))
                    Text("Moyenne 30 jours : \(trend.recentAverage.formatted(.number.precision(.fractionLength(1)))) mL/min·kg (\(trend.delta >= 0 ? "+" : "")\(trend.delta.formatted(.number.precision(.fractionLength(1)))) vs. les 90 jours précédents)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let alert = status.alert {
                    Label(alert.message,
                         systemImage: alert.severity == .warning ? "exclamationmark.triangle.fill" : "info.circle.fill")
                        .font(.callout)
                        .foregroundStyle(alert.severity == .warning ? Color.orange : Color.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)))
        }
    }

    private func vo2VerdictLabel(_ verdict: VO2MaxVerdict) -> String {
        switch verdict {
        case .rising: return "VO2max : en hausse"
        case .stable: return "VO2max : stable"
        case .declining: return "VO2max : en baisse"
        }
    }

    // MARK: - Semaines suivantes

    private func upcomingWeeksSection(_ plan: TrainingPlan) -> some View {
        let currentMonday = TrainingPlanner.monday(of: Date(), calendar: .current)
        let upcoming = plan.weeks.filter { $0.monday > currentMonday }
        return Group {
            if !upcoming.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Semaines suivantes").font(.title2.bold())
                    VStack(spacing: 8) {
                        ForEach(Array(upcoming.enumerated()), id: \.offset) { _, week in
                            upcomingWeekRow(week, rampFactor: plan.rampFactor, hrMax: plan.hrMax)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func upcomingWeekRow(_ week: PlannedWeek, rampFactor: Double, hrMax: Double) -> some View {
        let longRun = week.sessions.first { $0.kind == .longRun || $0.kind == .tuneUpRace }
        let hills = week.sessions.first { $0.kind == .hills }
        let isExpanded = expandedWeeks.contains(week.monday)
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { toggleWeek(week.monday) }
            } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(week.monday.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR"))))
                            .font(.callout.weight(.semibold))
                        Text(week.tuneUp.map { roleLabel(week.role) + " · " + $0.name } ?? roleLabel(week.role))
                            .font(.caption).foregroundStyle(week.tuneUp == nil ? Color.secondary : Color.teal)
                        Text(weekRoleCaption(week.role, rampFactor: rampFactor))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 16) {
                        statText(week.targetKm.formatted(.number.precision(.fractionLength(1))) + " km", icon: "figure.run")
                        if let longRun {
                            statText(longRun.targetKm.formatted(.number.precision(.fractionLength(1))) + " km",
                                    icon: longRun.kind == .tuneUpRace ? "flag.checkered" : "arrow.up.forward")
                        }
                        // D+ de la semaine : côtes et sortie longue (trail) ou course.
                        let weekClimb = (hills?.targetClimbM ?? 0) + (longRun?.targetClimbM ?? 0)
                        if weekClimb > 0 {
                            statText("D+ \(Int(weekClimb.rounded())) m", icon: "mountain.2")
                        }
                    }
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(Array(week.sessions.enumerated()), id: \.offset) { _, session in
                        plannedSessionRow(session, hrMax: hrMax)
                    }
                }
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.4)))
    }

    private func toggleWeek(_ monday: Date) {
        if expandedWeeks.contains(monday) { expandedWeeks.remove(monday) } else { expandedWeeks.insert(monday) }
    }

    /// Une séance prévue, telle qu'elle sera à courir : consigne, cible,
    /// zone cardiaque, allure et D+.
    @ViewBuilder
    private func plannedSessionRow(_ session: PlannedSession, hrMax: Double) -> some View {
        HStack(alignment: .top, spacing: 12) {
            sessionIcon(session.kind, highlighted: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(sessionLabel(session.kind) + (session.isOptional ? " (optionnelle)" : ""))
                    .font(.callout.weight(.semibold))
                Text(session.note).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(targetText(session)).font(.callout.monospacedDigit())
                Text(bpmRangeText(session.hrRange, hrMax: hrMax, kind: session.kind))
                    .font(.caption2).foregroundStyle(.secondary)
                if let pace = viewModel.paceGuide?.paceRange(for: session.kind) {
                    Text(PaceEngine.paceRangeText(pace))
                        .font(.caption2.monospacedDigit()).foregroundStyle(.teal)
                }
                if session.targetClimbM > 0 {
                    Text("D+ \(Int(session.targetClimbM.rounded())) m")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Semaines passées

    /// Chaque semaine du plan déjà terminée, la plus récente d'abord : ce qui
    /// était prévu, ce qui a été couru, et de quoi relire le détail.
    @ViewBuilder
    private func pastWeeksSection(hrMax: Double) -> some View {
        let currentMonday = TrainingPlanner.monday(of: Date(), calendar: .current)
        let past = viewModel.weekReviews.filter { $0.week.monday < currentMonday }
        if !past.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Semaines passées").font(.title2.bold())
                VStack(spacing: 8) {
                    ForEach(past, id: \.week.monday) { review in
                        pastWeekRow(review, hrMax: hrMax)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func pastWeekRow(_ review: WeekReview, hrMax: Double) -> some View {
        let week = review.week
        let progress = review.progress
        let isExpanded = expandedWeeks.contains(week.monday)
        let ratio = week.targetKm > 0 ? progress.executedKm / week.targetKm : 0
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { toggleWeek(week.monday) }
            } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(week.monday.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR"))))
                            .font(.callout.weight(.semibold))
                        Text(week.tuneUp.map { roleLabel(week.role) + " · " + $0.name } ?? roleLabel(week.role))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(progress.executedKm.formatted(.number.precision(.fractionLength(1)))
                             + " / " + week.targetKm.formatted(.number.precision(.fractionLength(1))) + " km")
                            .font(.callout.monospacedDigit())
                        ProgressView(value: min(ratio, 1))
                            .tint(ratio >= SessionMatcher.doneThreshold ? Color.teal : Color.orange)
                            .frame(width: 120)
                    }
                    Text("\(progress.requiredDoneCount)/\(progress.requiredCount)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(progress.requiredDoneCount == progress.requiredCount ? Color.green : Color.secondary)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background((progress.requiredDoneCount == progress.requiredCount ? Color.green : Color.secondary)
                            .opacity(0.12), in: Capsule())
                        .help("Séances prévues faites (hors optionnelle)")
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isExpanded {
                if let climb = progress.executedClimbM {
                    Text("D+ mesuré sur la semaine : \(Int(climb.rounded())) m")
                        .font(.caption).foregroundStyle(.secondary)
                }
                weekSessionsList(progress, monday: week.monday, hrMax: hrMax)
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.4)))
    }

    private func roleLabel(_ role: WeekRole) -> String {
        switch role {
        case .currentWeekClosing: return "Semaine en cours"
        case .build: return "Construction"
        case .recovery: return "Semaine allégée"
        case .tuneUp: return "Course de préparation"
        case .peak: return "Pic"
        case .taper: return "Affûtage"
        case .raceWeek: return "Semaine de course"
        }
    }

    private func weekRoleCaption(_ role: WeekRole, rampFactor: Double) -> String {
        switch role {
        case .currentWeekClosing:
            return "Trop entamée pour recevoir des cibles — la montée démarre lundi."
        case .build:
            let ramp = Int(((rampFactor - 1) * 100).rounded())
            return "Montée en charge — au plus +\(ramp) % sur la semaine précédente."
        case .recovery:
            return "On souffle : −30 % pour assimiler. La montée reprend la semaine suivante."
        case .tuneUp:
            return "La course remplace la sortie longue ; le reste de la semaine est facile."
        case .peak:
            return "Le plus gros volume du plan, deux semaines avant la course."
        case .taper:
            return "On allège pour arriver frais. Le travail est déjà fait."
        case .raceWeek:
            return "Volume minimal, jambes réveillées."
        }
    }

    // MARK: - Suppression

    private var deleteSection: some View {
        Button("Supprimer l'objectif", role: .destructive) {
            showingDeleteConfirmation = true
        }
        .padding(.top, 8)
    }

    // MARK: - Commun

    @ViewBuilder
    private func statText(_ text: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption2)
            Text(text).font(.caption).monospacedDigit()
        }
        .foregroundStyle(.secondary)
    }
}
