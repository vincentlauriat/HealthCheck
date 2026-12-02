import SwiftUI

/// L'en-tête de l'écran et sa carte héros : la course, le compte à rebours
/// en grand, les chiffres de l'objectif, puis ce que le plan ne peut pas
/// promettre et comment il est construit.
struct GoalHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let goal: RaceGoal
    let plan: TrainingPlan
    @Binding var showingPlanExplainer: Bool

    var body: some View {
        // Seules les semaines porteuses de cibles sont numérotées : la
        // semaine de clôture n'en est pas une. Si aujourd'hui ne tombe dans
        // aucune d'elles, la ligne est omise plutôt que fausse.
        let targetWeeks = plan.weeks.filter { $0.role != .currentWeekClosing }
        let weekIndex = targetWeeks.firstIndex { $0.monday == TrainingLabels.currentMonday }

        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            ScreenHeader(
                eyebrow: "Objectif · " + HCFormat.longDate(goal.raceDate),
                title: headlineText(weekIndex: weekIndex, weekCount: targetWeeks.count),
                tint: HCColor.brand
            )
            heroCard(weekIndex: weekIndex, weekCount: targetWeeks.count)
        }
    }

    // MARK: - La phrase

    /// « Trail des Lacs dans 42 jours : semaine 5 sur 11, montée en charge. »
    /// Une seule phrase, composée du compte à rebours et de la place dans le
    /// plan ; chaque morceau manquant est omis plutôt qu'inventé.
    private func headlineText(weekIndex: Int?, weekCount: Int) -> String {
        var text = goal.name + countdownSentence
        if plan.isMaintenance {
            text += " : plan de maintien."
        } else if let weekIndex {
            let role = plan.weeks.first { $0.monday == TrainingLabels.currentMonday }?.role
            text += " : semaine \(weekIndex + 1) sur \(weekCount)"
            if let role, let phase = phaseLabel(role) {
                text += ", \(phase)"
            }
            text += "."
        } else if plan.weeks.contains(where: { $0.monday == TrainingLabels.currentMonday && $0.role == .currentWeekClosing }) {
            text += " : la montée démarre lundi."
        } else {
            text += "."
        }
        return text
    }

    private var countdownSentence: String {
        let days = daysToRace
        switch days {
        case ..<0: return " il y a \(-days) jour\(days < -1 ? "s" : "")"
        case 0: return ", c'est aujourd'hui"
        case 1: return " demain"
        default: return " dans \(days) jours"
        }
    }

    private func phaseLabel(_ role: WeekRole) -> String? {
        switch role {
        case .build: return "montée en charge"
        case .recovery: return "semaine allégée"
        case .tuneUp: return "course de préparation"
        case .peak: return "pic de volume"
        case .taper: return "affûtage"
        case .raceWeek: return "semaine de course"
        case .currentWeekClosing: return nil
        }
    }

    private var daysToRace: Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day],
            from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: goal.raceDate)).day ?? 0
    }

    private var countdownText: String {
        "J\u{2212}\(daysToRace)"
    }

    // MARK: - La carte

    @ViewBuilder
    private func heroCard(weekIndex: Int?, weekCount: Int) -> some View {
        HStack(alignment: .top, spacing: HCSpacing.xxl) {
            VStack(alignment: .leading, spacing: 2) {
                Text("jours").hcEyebrow()
                Text(countdownText)
                    .font(HCType.display)
                    .monospacedDigit()
                    .foregroundStyle(HCColor.brand)
            }
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                Text(goal.name).font(HCType.sectionTitle)
                HStack(spacing: HCSpacing.lg) {
                    StatText("\(goal.distanceKm.formatted(.number.precision(.fractionLength(1)))) km", systemImage: "location.fill")
                    StatText("D+ \(Int(goal.elevationGainM.rounded())) m", systemImage: "mountain.2.fill")
                    if let minutes = goal.targetTimeMinutes {
                        StatText("Objectif " + PaceEngine.durationText(minutes: minutes), systemImage: "stopwatch")
                    }
                    if let weekIndex {
                        StatText("Semaine \(weekIndex + 1) sur \(weekCount)", systemImage: "calendar")
                    }
                }
                if plan.isMaintenance {
                    Tag(text: "Trop tard pour progresser — plan de maintien", color: HCColor.caution,
                        systemImage: "exclamationmark.triangle.fill")
                }
                if plan.longestPlannedRunKm < goal.distanceKm {
                    Text(honestLimitText)
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                planExplainerDisclosure
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .hcHeroCard(tint: HCColor.brand)
    }

    /// La sortie la plus longue du plan comparée à la distance de course :
    /// le chiffre le plus déterminant de l'écran, jusque-là passé sous silence.
    private var honestLimitText: String {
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
    private var planExplainerDisclosure: some View {
        Button {
            withAnimation(HCMotion.animation(.snappy, reduceMotion: reduceMotion)) { showingPlanExplainer.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text("Comment ce plan est construit").font(.caption)
                Image(systemName: showingPlanExplainer ? "chevron.up" : "chevron.down").font(.caption2)
            }
            .foregroundStyle(HCColor.secondaryText)
        }
        .buttonStyle(.plain)
        if showingPlanExplainer {
            Text(planExplainerText)
                .font(.caption)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var planExplainerText: String {
        // Plan de maintien (spec §5.2) : aucune semaine ne monte, donc la
        // phrase d'arc décrirait quelque chose qui n'existe pas, et
        // « base mesurée / +N % » n'a pas de sens sans rampe.
        if plan.isMaintenance {
            return "Trop tard pour progresser : ce plan entretient votre forme jusqu'à la course sans "
                + "chercher à l'augmenter."
        }

        let rampPercent = Int(((plan.rampFactor - 1) * 100).rounded())
        var text = Self.planArcText(rampWeeks: plan.rampWeekCount, taperWeeks: plan.taperWeekCount)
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
    static func planArcText(rampWeeks: Int, taperWeeks: Int) -> String {
        let up = rampWeeks == 1
            ? "Une semaine qui monte"
            : "\(HCFormat.capitalized(frenchWeekCount(rampWeeks))) semaines qui montent"
        let down = taperWeeks == 1
            ? "une qui redescend"
            : "\(frenchWeekCount(taperWeeks)) qui redescendent"
        return "\(up), \(down)."
    }

    /// Nombre d'une semaine en toutes lettres, accordé au féminin (accorde
    /// avec « semaine(s) »). Retombe sur le chiffre au-delà de la table :
    /// un plan ne dépasse jamais quelques dizaines de semaines, mais mieux
    /// vaut un chiffre correct qu'un mot halluciné sur un cas extrême.
    static func frenchWeekCount(_ n: Int) -> String {
        let words: [String] = ["zéro", "une", "deux", "trois", "quatre", "cinq", "six", "sept",
                     "huit", "neuf", "dix", "onze", "douze", "treize", "quatorze",
                     "quinze", "seize", "dix-sept", "dix-huit", "dix-neuf", "vingt"]
        return n >= 0 && n < words.count ? words[n] : "\(n)"
    }
}

// MARK: - Fixtures de preview

#if DEBUG
/// Un plan de onze semaines calé sur le lundi courant, pour que les previews
/// montrent l'écran tel qu'il se lit en pleine montée : trois semaines
/// courues, la semaine en cours, puis pic, affûtage et course.
enum TrainingPreviewData {
    static let calendar = Calendar.current
    static let monday = TrainingPlanner.monday(of: Date(), calendar: calendar)

    static func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: monday) ?? monday
    }

    static let goal = RaceGoal(id: "preview-goal", name: "Trail des Lacs", raceDate: day(34),
                               distanceKm: 32, elevationGainM: 1_400, objective: .targetTime,
                               createdAt: day(-28), targetTimeMinutes: 255)

    static let tuneUp = RaceGoal(id: "preview-tuneup", name: "10 km de Chambéry", raceDate: day(13),
                                 distanceKm: 10, elevationGainM: 80, objective: .finishComfortable,
                                 createdAt: day(-28), priority: .tuneUp)

    static func session(_ kind: SessionKind, km: Double, climb: Double = 0, minutes: Double? = nil) -> PlannedSession {
        PlannedSession(kind: kind, targetKm: km, targetMinutes: minutes, targetClimbM: climb,
                       hrRange: kind == .hills || kind == .vo2MaxIntervals ? 158...172 : 120...145,
                       note: "Allure facile, conversation possible du début à la fin.",
                       rationale: "La sortie longue construit l'endurance de base : c'est elle qui fait tenir la distance de course.")
    }

    static func week(_ offset: Int, _ role: WeekRole, km: Double, tuneUp: RaceGoal? = nil) -> PlannedWeek {
        PlannedWeek(monday: day(offset * 7), role: role, targetKm: km, sessions: [
            session(.baseEndurance, km: km * 0.3),
            session(.hills, km: km * 0.25, climb: 300),
            session(tuneUp == nil ? .longRun : .tuneUpRace, km: km * 0.45, climb: 500)
        ], tuneUp: tuneUp)
    }

    static let plan = TrainingPlan(
        goal: goal,
        weeks: [
            week(-3, .build, km: 30), week(-2, .build, km: 33), week(-1, .recovery, km: 24),
            week(0, .build, km: 36), week(1, .tuneUp, km: 30, tuneUp: tuneUp), week(2, .peak, km: 42),
            week(3, .taper, km: 31), week(4, .raceWeek, km: 18)
        ],
        hrMax: 185, isMaintenance: false, anchorBaseKm: 27.5, rampFactor: 1.10, volumeCapKm: 69)
}

#Preview("Objectif") {
    GoalHero(goal: TrainingPreviewData.goal, plan: TrainingPreviewData.plan,
             showingPlanExplainer: .constant(true))
        .padding()
        .frame(width: 960)
}
#endif
