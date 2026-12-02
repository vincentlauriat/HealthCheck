import SwiftUI

// MARK: - Libellés communs aux séances et aux semaines

/// Les textes que plusieurs vues de l'entraînement partagent : nom d'une
/// séance, son symbole, sa cible, sa zone cardiaque, le rôle d'une semaine.
/// Regroupés ici pour qu'une séance se présente de la même façon dans la
/// semaine en cours, les semaines à venir et les semaines passées.
enum TrainingLabels {
    static func session(_ kind: SessionKind) -> String {
        switch kind {
        case .longRun: return "Sortie longue"
        case .hills: return "Côtes"
        case .vo2MaxIntervals: return "Intervalles VO₂max"
        case .baseEndurance: return "Endurance"
        case .optionalEasy: return "Optionnelle"
        case .legOpener: return "Déverrouillage"
        case .tuneUpRace: return "Course"
        }
    }

    static func symbol(_ kind: SessionKind) -> String {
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

    static func target(_ session: PlannedSession) -> String {
        if session.targetKm > 0 {
            return session.targetKm.formatted(.number.precision(.fractionLength(1))) + " km"
        }
        if let minutes = session.targetMinutes {
            return "\(Int(minutes.rounded())) min"
        }
        return ""
    }

    static func bpmRange(_ range: ClosedRange<Double>, hrMax: Double, kind: SessionKind) -> String {
        let low = Int(range.lowerBound.rounded())
        let high = Int(range.upperBound.rounded())
        let pctLow = Int((range.lowerBound / hrMax * 100).rounded())
        let pctHigh = Int((range.upperBound / hrMax * 100).rounded())
        return "\(low)–\(high) bpm · \(pctLow)–\(pctHigh) % FC max · \(intensity(kind))"
    }

    static func intensity(_ kind: SessionKind) -> String {
        switch kind {
        case .longRun: return "endurance"
        case .hills, .vo2MaxIntervals: return "intensité"
        case .baseEndurance, .optionalEasy: return "récupération active"
        case .legOpener: return "réveil"
        case .tuneUpRace: return "course, à votre main"
        }
    }

    static func role(_ role: WeekRole) -> String {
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

    static func roleCaption(_ role: WeekRole, rampFactor: Double) -> String {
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

    /// « mar. 12 nov. » — le jour d'une sortie courue.
    static func runDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(HCFormat.locale))
    }

    /// Le lundi d'une semaine du plan : « 12 novembre ».
    static func weekMonday(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).locale(HCFormat.locale))
    }

    /// Le lundi de la semaine en cours, celui sur lequel tout l'écran se cale.
    static var currentMonday: Date {
        TrainingPlanner.monday(of: Date(), calendar: .current)
    }
}

/// Pastille d'une séance : teintée quand la séance est faite, grise sinon.
struct SessionIcon: View {
    let kind: SessionKind
    var highlighted = false

    var body: some View {
        IconBadge(systemImage: TrainingLabels.symbol(kind), tint: highlighted ? HCColor.brand : .secondary)
    }
}

// MARK: - Cette semaine

/// Les séances de la semaine en cours : prévues et appariées à ce qui a été
/// couru, puis les sorties hors plan.
struct WeekSessionsSection: View {
    let progress: WeekProgress
    let monday: Date
    let hrMax: Double
    let paceGuide: PaceGuide?
    let averageHeartRates: [Date: Double]
    @Binding var expandedRationale: String?

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Cette semaine", subtitle: summaryText)
            WeekSessionsList(progress: progress, monday: monday, hrMax: hrMax,
                             paceGuide: paceGuide, averageHeartRates: averageHeartRates,
                             expandedRationale: $expandedRationale)
                .hcCard()
        }
    }

    /// « 2 séances sur 3 · 18,4 km · D+ 320 m »
    private var summaryText: String {
        var text = "\(progress.requiredDoneCount) séance\(progress.requiredDoneCount > 1 ? "s" : "") "
            + "sur \(progress.requiredCount) · "
            + progress.executedKm.formatted(.number.precision(.fractionLength(1))) + " km"
        if let climb = progress.executedClimbM {
            text += " · D+ \(Int(climb.rounded())) m"
        }
        return text
    }
}

/// La liste des séances d'une semaine commencée, réutilisée telle quelle
/// pour relire une semaine passée.
struct WeekSessionsList: View {
    let progress: WeekProgress
    let monday: Date
    let hrMax: Double
    let paceGuide: PaceGuide?
    let averageHeartRates: [Date: Double]
    @Binding var expandedRationale: String?

    var body: some View {
        VStack(spacing: HCSpacing.sm) {
            ForEach(Array(progress.matched.enumerated()), id: \.offset) { index, matched in
                MatchedSessionRow(matched: matched, id: "\(monday.timeIntervalSince1970)-\(index)",
                                  hrMax: hrMax, paceGuide: paceGuide,
                                  averageHeartRates: averageHeartRates,
                                  expandedRationale: $expandedRationale)
            }
            ForEach(Array(progress.offPlan.enumerated()), id: \.offset) { _, workout in
                OffPlanRow(workout: workout, averageHeartRates: averageHeartRates)
            }
        }
    }
}

/// Une séance prévue et ce qui a été couru en face : état, cible, zone,
/// allure, puis la sortie appariée et le « Pourquoi ? » de la séance.
struct MatchedSessionRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let matched: MatchedSession
    /// `lundi-index`, pour que le « Pourquoi ? » déplié survive au
    /// rafraîchissement de la liste.
    let id: String
    let hrMax: Double
    let paceGuide: PaceGuide?
    let averageHeartRates: [Date: Double]
    @Binding var expandedRationale: String?

    /// Retrait des lignes de détail, aligné sur le texte à droite de l'icône.
    private let detailIndent: CGFloat = 28 + HCSpacing.md

    var body: some View {
        let isExpanded = expandedRationale == id
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            HStack(alignment: .top, spacing: HCSpacing.md) {
                SessionIcon(kind: matched.session.kind, highlighted: matched.isDone)
                VStack(alignment: .leading, spacing: 2) {
                    Text(TrainingLabels.session(matched.session.kind)).font(.callout.weight(.semibold))
                    Text(matched.session.note).font(.caption).foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(TrainingLabels.target(matched.session)).font(.callout.monospacedDigit())
                    Text(TrainingLabels.bpmRange(matched.session.hrRange, hrMax: hrMax, kind: matched.session.kind))
                        .font(.caption2).foregroundStyle(HCColor.secondaryText)
                    if let pace = paceGuide?.paceRange(for: matched.session.kind) {
                        Text(PaceEngine.paceRangeText(pace))
                            .font(.caption2.monospacedDigit()).foregroundStyle(HCColor.brand)
                    }
                }
                if matched.isDone {
                    Tag(text: "Fait", color: HCColor.good, systemImage: "checkmark.circle.fill")
                } else {
                    Tag(text: "À faire", systemImage: "circle")
                }
            }
            if let run = matched.executed {
                ExecutedLine(run: run, session: matched.session, averageHeartRates: averageHeartRates)
                    .padding(.leading, detailIndent)
            }
            if let check = matched.climbCheck {
                ClimbCheckLine(check: check, targetM: matched.session.targetClimbM)
                    .padding(.leading, detailIndent)
            }
            Button {
                withAnimation(HCMotion.animation(.snappy, reduceMotion: reduceMotion)) { expandedRationale = isExpanded ? nil : id }
            } label: {
                Label(isExpanded ? "Masquer" : "Pourquoi ?",
                      systemImage: isExpanded ? "chevron.up" : "questionmark.circle")
                    .font(.caption2)
                    .foregroundStyle(HCColor.secondaryText)
            }
            .buttonStyle(.plain)
            .padding(.leading, detailIndent)
            if isExpanded {
                Text(matched.session.rationale)
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, detailIndent)
            }
        }
        .hcInset()
    }
}

/// Ce qui a été couru, à côté de ce qui était prévu : jour, distance,
/// durée, allure, FC moyenne (et sa place dans la zone), D+.
struct ExecutedLine: View {
    let run: Workout
    let session: PlannedSession
    let averageHeartRates: [Date: Double]

    var body: some View {
        HStack(spacing: HCSpacing.md) {
            Text(TrainingLabels.runDay(run.startDate))
                .font(.caption.weight(.semibold))
            if let km = WorkoutStatsEngine.distanceKilometres(run) {
                StatText(km.formatted(.number.precision(.fractionLength(1))) + " km", systemImage: "location.fill")
            }
            if let minutes = WorkoutStatsEngine.durationMinutes(run) {
                StatText(PaceEngine.durationText(minutes: minutes), systemImage: "clock")
                if let km = WorkoutStatsEngine.distanceKilometres(run), km > 0 {
                    StatText(PaceEngine.paceText(minutesPerKm: minutes / km) + " /km", systemImage: "speedometer")
                }
            }
            if let bpm = averageHeartRates[run.startDate] {
                HeartRateText(bpm: bpm, zone: session.hrRange)
            }
            if let climb = run.elevationAscendedM, climb > 0 {
                StatText("D+ \(Int(climb.rounded())) m", systemImage: "mountain.2.fill")
            }
            Spacer(minLength: 0)
        }
    }
}

/// FC moyenne de la sortie, jugée par rapport à la zone prescrite.
struct HeartRateText: View {
    let bpm: Double
    let zone: ClosedRange<Double>

    var body: some View {
        let label: String
        let color: Color
        if bpm > zone.upperBound {
            label = "au-dessus de la zone"; color = HCColor.caution
        } else if bpm < zone.lowerBound {
            label = "sous la zone"; color = .secondary
        } else {
            label = "dans la zone"; color = HCColor.good
        }
        return HStack(spacing: 4) {
            Image(systemName: "heart.fill").font(.caption2)
            Text("\(Int(bpm.rounded())) bpm · \(label)").font(.caption).monospacedDigit()
        }
        .foregroundStyle(color)
        .help("FC moyenne de la sortie, comparée à la zone prescrite")
    }
}

/// Le D+ mesuré face au D+ prescrit, quand la séance en prescrivait un.
struct ClimbCheckLine: View {
    let check: ClimbCheck
    let targetM: Double

    var body: some View {
        let target = Int(targetM.rounded())
        switch check {
        case .reached(let measured):
            Label("D+ mesuré \(Int(measured.rounded())) m pour \(target) m prescrits", systemImage: "checkmark.seal.fill")
                .font(.caption).foregroundStyle(HCColor.good)
        case .short(let measured):
            Label("D+ mesuré \(Int(measured.rounded())) m pour \(target) m prescrits : parcours trop plat",
                  systemImage: "mountain.2")
                .font(.caption).foregroundStyle(HCColor.caution)
        case .unmeasured:
            Label("D+ non mesuré sur cette sortie (\(target) m prescrits)", systemImage: "questionmark.circle")
                .font(.caption).foregroundStyle(HCColor.secondaryText)
        }
    }
}

/// Une sortie de la semaine qu'aucune séance prévue n'a réclamée.
struct OffPlanRow: View {
    let workout: Workout
    let averageHeartRates: [Date: Double]

    private let detailIndent: CGFloat = 28 + HCSpacing.md

    var body: some View {
        let label = WorkoutStatsEngine.label(for: workout.activityType)
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            HStack(spacing: HCSpacing.md) {
                IconBadge(systemImage: WorkoutStatsEngine.icon(for: label), tint: .secondary)
                Text(label).font(.callout.weight(.semibold))
                Spacer()
                Text(TrainingPlanner.distanceKm(workout).formatted(.number.precision(.fractionLength(1))) + " km")
                    .font(.callout.monospacedDigit())
                Tag(text: "hors plan")
            }
            HStack(spacing: HCSpacing.md) {
                Text(TrainingLabels.runDay(workout.startDate))
                    .font(.caption.weight(.semibold))
                if let minutes = WorkoutStatsEngine.durationMinutes(workout) {
                    StatText(PaceEngine.durationText(minutes: minutes), systemImage: "clock")
                }
                if let bpm = averageHeartRates[workout.startDate] {
                    StatText("\(Int(bpm.rounded())) bpm", systemImage: "heart.fill")
                }
                if let climb = workout.elevationAscendedM, climb > 0 {
                    StatText("D+ \(Int(climb.rounded())) m", systemImage: "mountain.2.fill")
                }
            }
            .padding(.leading, detailIndent)
        }
        .hcInset()
    }
}
