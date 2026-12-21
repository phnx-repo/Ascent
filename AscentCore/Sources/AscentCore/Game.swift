import Foundation

/// What finishing a workout gave you. Shown on the results screen.
public struct WorkoutResult: Equatable {
    public var finishXP = 0
    public var workXP = 0
    /// True when the daily work XP cap cut this workout's work XP.
    public var hitDailyCap = false
    public var recordXP = 0
    public var records: [String] = []
    public var statGain: [Stat: Int] = [:]
    public var levelBefore = 1
    public var levelAfter = 1
    /// Ids of rewards this workout unlocked.
    public var unlocked: [String] = []

    public var totalXP: Int { finishXP + workXP + recordXP }
    public var leveledUp: Bool { levelAfter > levelBefore }
}

/// What claiming a quest gave you.
public struct QuestClaim: Equatable {
    public var xp = 0
    public var levelBefore = 1
    public var levelAfter = 1
    public var unlocked: [String] = []
}

/// The game rules that change your save. Every change goes through here,
/// so the screens never do their own XP maths.
extension SaveData {
    // MARK: Hero

    public mutating func createHero(name: String, birthDate: Date, now: Date, calendar: Calendar) -> Bool {
        guard let clean = HeroProfile.cleanName(name) else { return false }
        hero = HeroProfile(name: clean, birthDate: birthDate)
        refresh(now: now, calendar: calendar)
        return true
    }

    public func isMinor(now: Date, calendar: Calendar) -> Bool {
        hero?.isMinor(on: now, calendar: calendar) ?? false
    }

    /// The Coach can be used: switched on, and the hero is 18 or older.
    public func coachAllowed(now: Date, calendar: Calendar) -> Bool {
        settings.coachEnabled && hero != nil && !isMinor(now: now, calendar: calendar)
    }

    // MARK: Daily upkeep

    /// Call when the app opens or comes back: checks finished weeks for the streak,
    /// and makes new daily and weekly quests when a new day or week has started.
    @discardableResult
    public mutating func refresh(now: Date, calendar: Calendar) -> StreakReport {
        guard var hero else { return StreakReport() }
        let report = Streak.settle(&streak, workouts: workouts, weeklyTarget: settings.weeklyTarget,
                                   now: now, calendar: calendar)
        hero.addStatXP(.discipline, report.hitWeeks * GameConfig.disciplinePerTargetWeek)
        self.hero = hero

        let minor = hero.isMinor(on: now, calendar: calendar)
        let best = Progression.bestSets(in: workouts)

        let dayKey = GameCalendar.dayKey(now, calendar)
        if quests.dayKey != dayKey {
            quests.dayKey = dayKey
            quests.daily = Quests.makeDaily(dayKey: dayKey, best: best, isMinor: minor)
        }

        let weekKey = GameCalendar.weekKey(now, calendar)
        if quests.weekKey != weekKey {
            let thisWeek = GameCalendar.weekInterval(now, calendar)
            let lastWeekStart = calendar.date(byAdding: .day, value: -7, to: thisWeek.start) ?? thisWeek.start
            let lastWeekReps = workouts
                .filter { $0.date >= lastWeekStart && $0.date < thisWeek.start }
                .reduce(0) { $0 + $1.totalReps }
            quests.weekKey = weekKey
            quests.weekly = Quests.makeWeekly(weekKey: weekKey, weeklyTarget: settings.weeklyTarget,
                                              lastWeekReps: lastWeekReps)
            quests.boss = Quests.makeBoss(weekKey: weekKey, best: best, isMinor: minor)
        }

        if nextPlan == nil {
            nextPlan = Planner.nextPlan(history: workouts, isMinor: minor)
        }
        return report
    }

    // MARK: Workouts

    public mutating func startWorkout(now: Date, calendar: Calendar) {
        guard inProgress == nil else { return }
        let plan = nextPlan ?? Planner.nextPlan(history: workouts, isMinor: isMinor(now: now, calendar: calendar))
        inProgress = InProgressWorkout(startedAt: now, plan: plan)
    }

    public mutating func logSet(_ set: LoggedSet) {
        guard set.value > 0, ExerciseCatalog.find(set.exerciseID) != nil else { return }
        inProgress?.sets.append(set)
    }

    public mutating func undoLastSet() {
        guard inProgress?.sets.isEmpty == false else { return }
        inProgress?.sets.removeLast()
    }

    /// Adds an extra exercise to the workout you're doing.
    public mutating func addExercise(_ exerciseID: String, now: Date, calendar: Calendar) {
        guard let exercise = ExerciseCatalog.find(exerciseID),
              inProgress?.plan.exercises.contains(where: { $0.exerciseID == exerciseID }) == false else { return }
        let target = Planner.nextTarget(for: exercise, history: workouts, isMinor: isMinor(now: now, calendar: calendar))
        inProgress?.plan.exercises.append(
            PlannedExercise(exerciseID: exerciseID, sets: GameConfig.setsPerExercise, target: target))
    }

    public mutating func cancelWorkout() {
        inProgress = nil
    }

    /// Ends the workout you're doing and pays out XP. Returns nil if no sets were logged.
    public mutating func finishWorkout(now: Date, calendar: Calendar) -> WorkoutResult? {
        guard var hero, let current = inProgress else { return nil }
        let sets = current.sets.filter { $0.value > 0 }
        guard !sets.isEmpty else { return nil }

        var result = WorkoutResult()
        let before = Milestones(save: self)
        result.levelBefore = hero.level

        // Records: compared with your history BEFORE this workout.
        result.records = Progression.newRecords(sets, previousBest: Progression.bestSets(in: workouts))
        result.recordXP = min(result.records.count, GameConfig.maxRecordsPaidPerWorkout) * GameConfig.recordXP

        // Work XP, cut by the daily cap if needed.
        let today = GameCalendar.dayInterval(now, calendar)
        let earlierToday = workouts.filter { $0.date >= today.start && $0.date < today.end }
        let capLeft = max(0, GameConfig.dailyWorkXPCap - earlierToday.reduce(0) { $0 + $1.workXP })
        let rawWork = Progression.workXP(for: sets)
        result.workXP = min(rawWork, capLeft)
        result.hitDailyCap = rawWork > capLeft
        result.finishXP = GameConfig.finishWorkoutXP

        // Stats get the same share the cap allowed. Discipline: first workout of the day.
        let share = rawWork > 0 ? Double(result.workXP) / Double(rawWork) : 0
        for (stat, xp) in Progression.statXP(for: sets) {
            let gained = Int((Double(xp) * share).rounded())
            if gained > 0 { result.statGain[stat] = gained }
        }
        if earlierToday.isEmpty {
            result.statGain[.discipline, default: 0] += GameConfig.disciplinePerWorkoutDay
        }

        hero.totalXP += result.totalXP
        for (stat, xp) in result.statGain { hero.addStatXP(stat, xp) }
        result.levelAfter = hero.level
        self.hero = hero

        workouts.append(WorkoutSession(
            date: now, sets: sets,
            durationSeconds: max(0, Int(now.timeIntervalSince(current.startedAt))),
            workXP: result.workXP, xpEarned: result.totalXP, newRecords: result.records,
            statGain: Dictionary(uniqueKeysWithValues: result.statGain.map { ($0.key.rawValue, $0.value) })))
        inProgress = nil
        nextPlan = Planner.nextPlan(history: workouts, isMinor: hero.isMinor(on: now, calendar: calendar))

        result.unlocked = Rewards.newlyUnlocked(before: before, after: Milestones(save: self)).map(\.id)
        return result
    }

    /// Removes a workout (for example one logged by mistake) and takes back its XP.
    public mutating func deleteWorkout(_ id: UUID) {
        guard var hero, let index = workouts.firstIndex(where: { $0.id == id }) else { return }
        let workout = workouts.remove(at: index)
        hero.totalXP = max(0, hero.totalXP - workout.xpEarned)
        for (stat, xp) in workout.statGain {
            hero.statXP[stat] = max(0, (hero.statXP[stat] ?? 0) - xp)
        }
        self.hero = hero
    }

    // MARK: Quests

    /// The next step of every unfinished challenge chain.
    public var chainQuests: [Quest] {
        Quests.chains.compactMap { Quests.nextStep(of: $0, board: quests) }
    }

    /// How far along a quest is right now.
    public func progress(of quest: Quest, now: Date, calendar: Calendar) -> Int {
        let interval: DateInterval
        switch quest.scope {
        case .daily: interval = GameCalendar.dayInterval(now, calendar)
        case .weekly, .boss: interval = GameCalendar.weekInterval(now, calendar)
        case .chain: interval = DateInterval(start: .distantPast, end: .distantFuture)
        }
        return Quests.progress(quest.goal, workouts: workouts, bodyLogs: bodyLogs, in: interval, calendar: calendar)
    }

    /// Claims a finished quest's XP. Returns nil if it isn't finished or was already claimed.
    public mutating func claimQuest(_ id: String, now: Date, calendar: Calendar) -> QuestClaim? {
        guard var hero else { return nil }
        let all = quests.daily + quests.weekly + [quests.boss].compactMap { $0 } + chainQuests
        guard let quest = all.first(where: { $0.id == id }), !quest.claimed,
              progress(of: quest, now: now, calendar: calendar) >= quest.target else { return nil }

        let before = Milestones(save: self)
        var claim = QuestClaim(xp: quest.xp, levelBefore: hero.level)
        switch quest.scope {
        case .daily:
            if let i = quests.daily.firstIndex(where: { $0.id == id }) { quests.daily[i].claimed = true }
        case .weekly:
            if let i = quests.weekly.firstIndex(where: { $0.id == id }) { quests.weekly[i].claimed = true }
        case .boss:
            quests.boss?.claimed = true
            quests.bossesBeaten += 1
        case .chain:
            if let chain = Quests.chains.first(where: { id.hasPrefix("chain-\($0.id)-") }) {
                quests.chainSteps[chain.id, default: 0] += 1
            }
        }
        hero.totalXP += quest.xp
        claim.levelAfter = hero.level
        self.hero = hero
        claim.unlocked = Rewards.newlyUnlocked(before: before, after: Milestones(save: self)).map(\.id)
        return claim
    }

    /// Swaps today's unclaimed exercise quests for ones the Coach wrote.
    /// "Finish a workout" and anything already claimed stay.
    public mutating func useCoachDailyQuests(_ coachQuests: [Quest]) {
        guard !coachQuests.isEmpty else { return }
        let keep = quests.daily.filter { $0.claimed || $0.goal == .anyWorkout }
        quests.daily = keep + coachQuests.prefix(max(0, 3 - keep.count))
    }

    // MARK: Body

    public mutating func addBodyLog(_ log: BodyLog) {
        guard log.hasAnyValue else { return }
        bodyLogs.append(log)
        bodyLogs.sort { $0.date < $1.date }
    }

    public mutating func deleteBodyLog(_ id: UUID) {
        bodyLogs.removeAll { $0.id == id }
    }

    // MARK: Chat

    public mutating func addChat(_ message: ChatMessage) {
        chat.append(message)
        if chat.count > GameConfig.maxChatLines {
            chat.removeFirst(chat.count - GameConfig.maxChatLines)
        }
    }
}
