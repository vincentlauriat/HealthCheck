import SwiftUI

// MARK: - Semaines suivantes

/// Les semaines à venir du plan, une ligne par semaine : rôle, volume,
/// sortie longue, D+ ; dépliée, la liste des séances telles qu'elles
/// seront à courir.
struct UpcomingWeeksSection: View {
    let plan: TrainingPlan
    let paceGuide: PaceGuide?
    @Binding var expandedWeeks: Set<Date>

    var body: some View {
        let upcoming = plan.weeks.filter { $0.monday > TrainingLabels.currentMonday }
        if !upcoming.isEmpty {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Semaines suivantes")
                VStack(spacing: 0) {
                    ForEach(Array(upcoming.enumerated()), id: \.offset) { index, week in
                        UpcomingWeekRow(week: week, rampFactor: plan.rampFactor, hrMax: plan.hrMax,
                                        paceGuide: paceGuide, expandedWeeks: $expandedWeeks)
                        if index < upcoming.count - 1 {
                            Divider().padding(.vertical, HCSpacing.md)
                        }
                    }
                }
                .hcCard()
            }
        }
    }
}

struct UpcomingWeekRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let week: PlannedWeek
    let rampFactor: Double
    let hrMax: Double
    let paceGuide: PaceGuide?
    @Binding var expandedWeeks: Set<Date>

    var body: some View {
        let longRun = week.sessions.first { $0.kind == .longRun || $0.kind == .tuneUpRace }
        let hills = week.sessions.first { $0.kind == .hills }
        let isExpanded = expandedWeeks.contains(week.monday)
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            Button {
                withAnimation(HCMotion.animation(.snappy, reduceMotion: reduceMotion)) { expandedWeeks.toggle(week.monday) }
            } label: {
                HStack(spacing: HCSpacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TrainingLabels.weekMonday(week.monday))
                            .font(.callout.weight(.semibold))
                        Text(week.tuneUp.map { TrainingLabels.role(week.role) + " · " + $0.name }
                             ?? TrainingLabels.role(week.role))
                            .font(.caption).foregroundStyle(week.tuneUp == nil ? Color.secondary : HCColor.brand)
                        Text(TrainingLabels.roleCaption(week.role, rampFactor: rampFactor))
                            .font(.caption2).foregroundStyle(HCColor.secondaryText)
                    }
                    Spacer()
                    HStack(spacing: HCSpacing.lg) {
                        StatText(week.targetKm.formatted(.number.precision(.fractionLength(1))) + " km",
                                 systemImage: "figure.run")
                        if let longRun {
                            StatText(longRun.targetKm.formatted(.number.precision(.fractionLength(1))) + " km",
                                     systemImage: longRun.kind == .tuneUpRace ? "flag.checkered" : "arrow.up.forward")
                        }
                        // D+ de la semaine : côtes et sortie longue (trail) ou course.
                        let weekClimb = (hills?.targetClimbM ?? 0) + (longRun?.targetClimbM ?? 0)
                        if weekClimb > 0 {
                            StatText("D+ \(Int(weekClimb.rounded())) m", systemImage: "mountain.2")
                        }
                    }
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isExpanded {
                VStack(spacing: HCSpacing.sm) {
                    ForEach(Array(week.sessions.enumerated()), id: \.offset) { _, session in
                        PlannedSessionRow(session: session, hrMax: hrMax, paceGuide: paceGuide)
                    }
                }
            }
        }
    }
}

/// Une séance prévue, telle qu'elle sera à courir : consigne, cible,
/// zone cardiaque, allure et D+.
struct PlannedSessionRow: View {
    let session: PlannedSession
    let hrMax: Double
    let paceGuide: PaceGuide?

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            SessionIcon(kind: session.kind)
            VStack(alignment: .leading, spacing: 2) {
                Text(TrainingLabels.session(session.kind) + (session.isOptional ? " (optionnelle)" : ""))
                    .font(.callout.weight(.semibold))
                Text(session.note).font(.caption).foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(TrainingLabels.target(session)).font(.callout.monospacedDigit())
                Text(TrainingLabels.bpmRange(session.hrRange, hrMax: hrMax, kind: session.kind))
                    .font(.caption2).foregroundStyle(HCColor.secondaryText)
                if let pace = paceGuide?.paceRange(for: session.kind) {
                    Text(PaceEngine.paceRangeText(pace))
                        .font(.caption2.monospacedDigit()).foregroundStyle(HCColor.brand)
                }
                if session.targetClimbM > 0 {
                    Text("D+ \(Int(session.targetClimbM.rounded())) m")
                        .font(.caption2.monospacedDigit()).foregroundStyle(HCColor.secondaryText)
                }
            }
        }
        .hcInset()
    }
}

// MARK: - Semaines passées

/// Chaque semaine du plan déjà terminée, la plus récente d'abord : ce qui
/// était prévu, ce qui a été couru, et de quoi relire le détail.
struct PastWeeksSection: View {
    let reviews: [WeekReview]
    let hrMax: Double
    let paceGuide: PaceGuide?
    let averageHeartRates: [Date: Double]
    @Binding var expandedWeeks: Set<Date>
    @Binding var expandedRationale: String?

    var body: some View {
        let past = reviews.filter { $0.week.monday < TrainingLabels.currentMonday }
        if !past.isEmpty {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Semaines passées")
                VStack(spacing: 0) {
                    ForEach(Array(past.enumerated()), id: \.element.week.monday) { index, review in
                        PastWeekRow(review: review, hrMax: hrMax, paceGuide: paceGuide,
                                    averageHeartRates: averageHeartRates,
                                    expandedWeeks: $expandedWeeks, expandedRationale: $expandedRationale)
                        if index < past.count - 1 {
                            Divider().padding(.vertical, HCSpacing.md)
                        }
                    }
                }
                .hcCard()
            }
        }
    }
}

struct PastWeekRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let review: WeekReview
    let hrMax: Double
    let paceGuide: PaceGuide?
    let averageHeartRates: [Date: Double]
    @Binding var expandedWeeks: Set<Date>
    @Binding var expandedRationale: String?

    var body: some View {
        let week = review.week
        let progress = review.progress
        let isExpanded = expandedWeeks.contains(week.monday)
        let ratio = week.targetKm > 0 ? progress.executedKm / week.targetKm : 0
        let allDone = progress.requiredDoneCount == progress.requiredCount
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            Button {
                withAnimation(HCMotion.animation(.snappy, reduceMotion: reduceMotion)) { expandedWeeks.toggle(week.monday) }
            } label: {
                HStack(spacing: HCSpacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TrainingLabels.weekMonday(week.monday))
                            .font(.callout.weight(.semibold))
                        Text(week.tuneUp.map { TrainingLabels.role(week.role) + " · " + $0.name }
                             ?? TrainingLabels.role(week.role))
                            .font(.caption).foregroundStyle(HCColor.secondaryText)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(progress.executedKm.formatted(.number.precision(.fractionLength(1)))
                             + " / " + week.targetKm.formatted(.number.precision(.fractionLength(1))) + " km")
                            .font(.callout.monospacedDigit())
                        ProgressView(value: min(ratio, 1))
                            .tint(ratio >= SessionMatcher.doneThreshold ? HCColor.brand : HCColor.caution)
                            .frame(width: 120)
                    }
                    Tag(text: "\(progress.requiredDoneCount)/\(progress.requiredCount)",
                        color: allDone ? HCColor.good : .secondary)
                        .monospacedDigit()
                        .help("Séances prévues faites (hors optionnelle)")
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isExpanded {
                if let climb = progress.executedClimbM {
                    Text("D+ mesuré sur la semaine : \(Int(climb.rounded())) m")
                        .font(.caption).foregroundStyle(HCColor.secondaryText)
                }
                WeekSessionsList(progress: progress, monday: week.monday, hrMax: hrMax,
                                 paceGuide: paceGuide, averageHeartRates: averageHeartRates,
                                 expandedRationale: $expandedRationale)
            }
        }
    }
}

private extension Set where Element == Date {
    /// Déplie ou replie une semaine, par son lundi.
    mutating func toggle(_ monday: Date) {
        if contains(monday) { remove(monday) } else { insert(monday) }
    }
}
