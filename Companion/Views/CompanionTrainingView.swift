import SwiftUI

/// Les blocs de l'Entraînement auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`).
enum TrainingBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, hero, week, load, upcoming, link

    /// Sur l'écran large, la charge et le VO₂max partagent la rangée des
    /// séances de la semaine : c'est elle qu'on retrouve en tête.
    func resolved(wide: Bool) -> TrainingBlock {
        wide && self == .load ? .week : self
    }
}

/// Onglet « Entraînement ». Deux sources, chacune à sa place : la charge et
/// le VO2max sont calculés localement par `TrainingViewModel` sur la base de
/// l'iPhone, le plan vient du cache alimenté par le Mac
/// (`CompanionViewModel`). Les objectifs de course se créent sur le Mac, donc
/// `race_goal` est vide ici — sans objectif, le plan local et la progression
/// n'ont pas de sens, mais le suivi de charge reste pertinent : c'est le mode
/// « entre deux courses », et c'est ce que l'écran affiche.
///
/// Le plan en cache vivait dans l'écran Synchro jusqu'au SP3. Il a déménagé
/// ici : l'appairage est une configuration, le plan est un contenu quotidien.
/// Il reste en lecture seule sur l'iPhone.
struct CompanionTrainingView: View {
    @ObservedObject var viewModel: TrainingViewModel
    @ObservedObject var planViewModel: CompanionViewModel
    /// Ouvre Séances : la racine en fait la section courante, pour qu'une
    /// rotation ou un pli la retrouve.
    let showWorkouts: () -> Void

    var body: some View {
        ScrollView {
            TrainingContent(viewModel: viewModel, planViewModel: planViewModel, showWorkouts: showWorkouts)
                .hcScreen()
        }
        .scrollMemory(TrainingBlock.self, key: CompanionSceneStorage.scroll(.training),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .refreshable { try? viewModel.load() }
    }
}

/// Le contenu de l'Entraînement, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : en-tête, plan (course et compte à rebours), séances de la
/// semaine, charge et VO₂max, semaines à venir, lien vers Séances. Large :
/// le plan sur toute la largeur, puis les séances de la semaine à côté de la
/// charge et du VO₂max, comme sur le Mac.
struct TrainingContent: View {
    @ObservedObject var viewModel: TrainingViewModel
    @ObservedObject var planViewModel: CompanionViewModel
    let showWorkouts: () -> Void

    @Environment(\.isWideLayout) private var isWide

    /// Le plan n'a de sens qu'appairé : c'est le Mac qui le calcule. Non
    /// appairé, l'onglet reste utile — la charge et le VO2max, eux, ne
    /// dépendent de rien d'extérieur.
    private var plan: TrainingPlanResponse? {
        planViewModel.isPaired ? planViewModel.trainingPlan : nil
    }

    private var loadColumnContent: LoadColumnContent {
        Self.loadColumnContent(hasAssessment: viewModel.assessment != nil,
                               hasVO2Trend: viewModel.vo2MaxStatus?.trend != nil,
                               hasVO2Alert: viewModel.vo2MaxStatus?.alert != nil)
    }

    /// Ce que montre la colonne charge et VO₂max.
    struct LoadColumnContent: Equatable {
        var load: Bool
        var vo2Card: Bool
        /// Une alerte VO₂max sans tendance (pas assez de mesures récentes)
        /// s'affiche seule, même sans charge calculée.
        var vo2AlertOnly: Bool
        var emptyState: Bool
    }

    /// Comme avant la refonte : l'état vide quand ni charge ni tendance
    /// VO₂max n'existent, et l'alerte VO₂max dès qu'elle existe, état vide
    /// ou pas.
    static func loadColumnContent(hasAssessment: Bool, hasVO2Trend: Bool, hasVO2Alert: Bool) -> LoadColumnContent {
        LoadColumnContent(load: hasAssessment,
                          vo2Card: hasVO2Trend,
                          vo2AlertOnly: !hasVO2Trend && hasVO2Alert,
                          emptyState: !hasAssessment && !hasVO2Trend)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            CompanionScreenHeader(section: .training, verdict: verdict,
                                  tint: plan?.goal == nil ? nil : HCColor.brand)
                .id(TrainingBlock.header)

            if planViewModel.isPaired {
                planHero.id(TrainingBlock.hero)
            }

            if isWide {
                wideRow.id(TrainingBlock.week)
            } else {
                if let week = currentWeek {
                    weekCard(week).id(TrainingBlock.week)
                }
                loadColumn.id(TrainingBlock.load)
            }

            if !upcomingWeeks.isEmpty {
                upcomingSection.id(TrainingBlock.upcoming)
            }

            workoutsLink.id(TrainingBlock.link)
        }
        .scrollTargetLayout()
    }

    // MARK: - En-tête

    /// « Trail des Lacs dans 42 jours. » — sans objectif, le nom de la
    /// section en tient lieu.
    private var verdict: String? {
        guard let goal = plan?.goal else { return nil }
        return goal.name + Self.countdownSentence(days: daysToRace(goal)) + "."
    }

    static func countdownSentence(days: Int) -> String {
        switch days {
        case ..<0: return " il y a \(-days) jour\(days < -1 ? "s" : "")"
        case 0: return ", c'est aujourd'hui"
        case 1: return " demain"
        default: return " dans \(days) jours"
        }
    }

    private func daysToRace(_ goal: TrainingGoalSummary) -> Int {
        Self.daysToRace(goal.raceDate, now: viewModel.now(), calendar: viewModel.calendar)
    }

    /// Jours calendaires entre aujourd'hui et la course, négatif une fois
    /// passée. L'horloge et le calendrier sont ceux du view model.
    static func daysToRace(_ raceDate: Date, now: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                to: calendar.startOfDay(for: raceDate)).day ?? 0
    }

    // MARK: - Plan (cache alimenté par le Mac)

    @ViewBuilder
    private var planHero: some View {
        if let plan = planViewModel.trainingPlan {
            VStack(alignment: .leading, spacing: HCSpacing.lg) {
                SectionHeader("Plan d'entraînement") { refreshButton }
                if let goal = plan.goal {
                    goalSummary(goal)
                }
                if let message = plan.message {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hcHeroCard(tint: HCColor.brand, padding: HCSpacing.lg)
        } else {
            emptyPlanCard
        }
    }

    @ViewBuilder
    private var refreshButton: some View {
        if planViewModel.isLoadingTrainingPlan {
            ProgressView()
        } else {
            Button {
                Task { await planViewModel.refreshTrainingPlan() }
            } label: {
                Label("Actualiser", systemImage: "arrow.clockwise")
                    .labelStyle(.iconOnly)
                    // Une icône seule : la zone de toucher fait au moins
                    // 44 points, comme le demandent les règles d'iOS.
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Actualiser le plan d'entraînement")
        }
    }

    /// La course : le compte à rebours en grand, puis son nom, sa date, ses
    /// chiffres et la semaine du plan en cours.
    private func goalSummary(_ goal: TrainingGoalSummary) -> some View {
        HStack(alignment: .top, spacing: HCSpacing.xl) {
            Text("J\u{2212}\(max(daysToRace(goal), 0))")
                .font(HCType.display)
                .monospacedDigit()
                .foregroundStyle(HCColor.brand)
                .lineLimit(1)
                .fixedSize()
            VStack(alignment: .leading, spacing: HCSpacing.sm) {
                Text(goal.name)
                    .font(HCType.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                Text(goal.raceDate.formatted(.dateTime.day().month(.wide).year().locale(HCFormat.locale)))
                    .font(.subheadline)
                    .foregroundStyle(HCColor.secondaryText)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: HCSpacing.md) { goalFacts(goal) }
                    VStack(alignment: .leading, spacing: HCSpacing.xs) { goalFacts(goal) }
                }
                if let week = currentWeek {
                    StatText("\(week.role) · \(WorkoutFormat.distance(week.targetKm))", systemImage: "calendar")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func goalFacts(_ goal: TrainingGoalSummary) -> some View {
        StatText(WorkoutFormat.distance(goal.distanceKm), systemImage: "figure.run")
        StatText("D+ \(Int(goal.elevationGainM.rounded())) m", systemImage: "mountain.2.fill")
    }

    private var emptyPlanCard: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            Label("Aucun plan local", systemImage: "calendar.badge.exclamationmark")
                .font(.headline)
            Text("Actualisez le plan quand le Mac est ouvert. Le dernier plan reçu restera ensuite disponible hors ligne.")
                .font(.callout)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await planViewModel.refreshTrainingPlan() }
            } label: {
                Label("Actualiser le plan", systemImage: "arrow.clockwise")
            }
            .disabled(planViewModel.isLoadingTrainingPlan)
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }

    // MARK: - Semaines du plan

    private var currentWeek: TrainingWeekSummary? {
        guard let plan else { return nil }
        let currentMonday = monday(of: Date())
        return plan.weeks.first { Calendar.current.isDate($0.monday, inSameDayAs: currentMonday) }
            ?? plan.weeks.first { $0.monday >= currentMonday }
            ?? plan.weeks.last
    }

    /// Les douze semaines suivantes, sans celle qui est affichée en tête.
    private var upcomingWeeks: [TrainingWeekSummary] {
        guard let plan else { return [] }
        let currentMonday = monday(of: Date())
        return plan.weeks
            .filter { $0.monday >= currentMonday }
            .prefix(12)
            .filter { week in
                guard let currentWeek else { return true }
                return !Calendar.current.isDate(week.monday, inSameDayAs: currentWeek.monday)
            }
    }

    /// L'en-tête hors de la carte, comme « Charge » et « VO₂max » : en
    /// large, les deux colonnes partent de la même hauteur.
    private func weekCard(_ week: TrainingWeekSummary) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Cette semaine",
                          subtitle: "\(week.role) · \(WorkoutFormat.distance(week.targetKm))")
            sessionList(week)
                .frame(maxWidth: .infinity, alignment: .leading)
                .hcCard(padding: HCSpacing.md)
        }
    }

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Prochaines semaines")
            VStack(alignment: .leading, spacing: HCSpacing.sm) {
                ForEach(upcomingWeeks, id: \.monday) { week in
                    DisclosureGroup {
                        sessionList(week)
                            .padding(.top, HCSpacing.sm)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(week.monday.formatted(.dateTime.day().month(.wide).locale(HCFormat.locale)))
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(week.role) · \(WorkoutFormat.distance(week.targetKm)) · \(week.sessions.count) séance(s)")
                                .font(.caption)
                                .foregroundStyle(HCColor.secondaryText)
                                .monospacedDigit()
                        }
                    }
                    .tint(HCColor.secondaryText)
                    .hcCard(padding: HCSpacing.md)
                }
            }
        }
    }

    private func sessionList(_ week: TrainingWeekSummary) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            if week.sessions.isEmpty {
                Text("Aucune séance cible cette semaine.")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(week.sessions.enumerated()), id: \.offset) { index, session in
                    sessionRow(session, id: planViewModel.trainingSessionID(week: week, session: session, index: index))
                }
            }
        }
    }

    /// Une séance prévue : la case « fait » se coche à la main, le plan,
    /// lui, ne se modifie que sur le Mac.
    private func sessionRow(_ session: TrainingSessionSummary, id: String) -> some View {
        let isCompleted = planViewModel.isTrainingSessionCompleted(id: id)

        return HStack(alignment: .top, spacing: HCSpacing.md) {
            Button {
                planViewModel.toggleTrainingSessionCompleted(id: id)
            } label: {
                Image(systemName: isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isCompleted ? HCColor.brand : .secondary)
                    // Cible de 44 points, le minimum tactile d'iOS.
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCompleted ? "Marquer comme non fait" : "Marquer comme fait")

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(session.kind)
                        .font(.callout.weight(.semibold))
                    Spacer(minLength: HCSpacing.sm)
                    Text(session.targetText)
                        .font(.callout.monospacedDigit())
                }
                Text(session.detailText)
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                Text(session.note)
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                if !session.rationale.isEmpty {
                    Text(session.rationale)
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .opacity(isCompleted ? 0.58 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcInset()
    }

    // MARK: - Charge et VO2max (calcul local)

    /// Écran large : les séances de la semaine à côté de la charge et du
    /// VO₂max (260 points) ; sans plan, la charge et le VO₂max côte à côte.
    @ViewBuilder
    private var wideRow: some View {
        if let week = currentWeek {
            HStack(alignment: .top, spacing: HCSpacing.lg) {
                weekCard(week)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                loadColumn
                    .frame(width: HCLayout.sideColumnWidth, alignment: .topLeading)
            }
        } else {
            loadColumn
        }
    }

    @ViewBuilder
    private var loadColumn: some View {
        let content = loadColumnContent
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            if content.load, let assessment = viewModel.assessment {
                loadCard(assessment)
            }
            if content.vo2Card, let status = viewModel.vo2MaxStatus, let trend = status.trend {
                HomeVO2Card(trend: trend, alert: status.alert)
            }
            if content.vo2AlertOnly, let alert = viewModel.vo2MaxStatus?.alert {
                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("VO₂max")
                    InlineAlert(alert).hcCard()
                }
            }
            if content.emptyState {
                EmptyState(title: "Pas encore de séance enregistrée",
                           message: "Vos sorties apparaîtront ici dès qu'elles seront enregistrées dans Santé.",
                           systemImage: "figure.run")
            }
        }
    }

    /// Charge aiguë, chronique et leur ratio, l'une sous l'autre : trois
    /// tuiles côte à côte ne tiennent pas dans 370 points.
    private func loadCard(_ assessment: LoadAssessment) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Charge")
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                StatTile(style: .acuteLoad,
                         value: assessment.acuteKm.formatted(.number.precision(.fractionLength(1))),
                         layout: .compact)
                StatTile(style: .chronicLoad,
                         value: assessment.chronicWeeklyKm.formatted(.number.precision(.fractionLength(1))),
                         layout: .compact)
                if let acwr = assessment.acwr {
                    StatTile(style: .loadRatio,
                             value: acwr.formatted(.number.precision(.fractionLength(2))),
                             layout: .compact)
                }
                ForEach(Array(assessment.alerts.enumerated()), id: \.offset) { _, alert in
                    InlineAlert(alert)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hcCard()
        }
    }

    // MARK: - Lien vers Séances

    private var workoutsLink: some View {
        Button(action: showWorkouts) {
            HStack(spacing: HCSpacing.md) {
                IconBadge(systemImage: "list.bullet", tint: HCColor.brand)
                Text("Voir mes séances").font(.callout)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HCColor.secondaryText)
            }
            .contentShape(Rectangle())
            .hcCard(padding: HCSpacing.md)
        }
        .buttonStyle(.plain)
    }

    private func monday(of date: Date) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: start)
        let offset = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -offset, to: start) ?? start
    }
}
