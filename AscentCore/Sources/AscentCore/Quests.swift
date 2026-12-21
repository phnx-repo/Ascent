import Foundation

/// What a quest asks you to do. Progress is always worked out from your saved workouts,
/// so it can never get out of sync.
public enum QuestGoal: Codable, Equatable {
    case anyWorkout                   // finish workouts (target = how many)
    case reps(exercise: String)       // total reps of one exercise
    case seconds(exercise: String)    // total seconds of one hold or cardio exercise
    case totalReps                    // total reps of anything
    case trainingDays                 // different days trained
    case bodyLog                      // log your body weight or measurements
    case singleSet(exercise: String)  // reach the target in ONE set (used by boss fights)
}

public enum QuestScope: String, Codable {
    case daily, weekly, boss, chain
}

public struct Quest: Codable, Identifiable, Equatable {
    public var id: String
    public var title: String
    public var goal: QuestGoal
    public var target: Int
    public var xp: Int
    public var scope: QuestScope
    public var claimed: Bool
    /// True when the Coach wrote it (shown with a small mark).
    public var fromCoach: Bool

    public init(id: String, title: String, goal: QuestGoal, target: Int, xp: Int,
                scope: QuestScope, claimed: Bool = false, fromCoach: Bool = false) {
        self.id = id
        self.title = title
        self.goal = goal
        self.target = target
        self.xp = xp
        self.scope = scope
        self.claimed = claimed
        self.fromCoach = fromCoach
    }
}

/// The quests on offer right now. Saved, so a day's quests don't change when you reopen the app.
public struct QuestBoard: Codable, Equatable {
    public var dayKey: String = ""
    public var daily: [Quest] = []
    public var weekKey: String = ""
    public var weekly: [Quest] = []
    public var boss: Quest?
    /// Bosses beaten in total (for badges and titles).
    public var bossesBeaten: Int = 0
    /// How many steps of each challenge chain you've claimed.
    public var chainSteps: [String: Int] = [:]

    public init() {}
}

/// A challenge chain: steps that get bigger, counted over your whole history.
public struct QuestChain: Equatable {
    public let id: String
    public let name: String
    public let goal: QuestGoal
    public let steps: [Int]
}

public enum Quests {
    public static let chains: [QuestChain] = [
        QuestChain(id: "iron", name: "Iron Path", goal: .totalReps, steps: [500, 2000, 5000, 10000, 25000]),
        QuestChain(id: "steady", name: "Steady Path", goal: .trainingDays, steps: [5, 20, 50, 100, 200]),
        QuestChain(id: "rope", name: "Rope Path", goal: .seconds(exercise: "jump_rope"), steps: [600, 3000, 10000, 30000]),
        QuestChain(id: "core", name: "Plank Path", goal: .seconds(exercise: "plank"), steps: [300, 1200, 3600, 10000]),
        QuestChain(id: "bar", name: "Bar Path", goal: .reps(exercise: "pullup"), steps: [25, 100, 300, 1000]),
    ]

    // MARK: Progress

    /// How far along a goal is, using only workouts and body logs inside `interval`.
    public static func progress(_ goal: QuestGoal, workouts: [WorkoutSession], bodyLogs: [BodyLog],
                                in interval: DateInterval, calendar: Calendar) -> Int {
        let inside = workouts.filter { $0.date >= interval.start && $0.date < interval.end }
        switch goal {
        case .anyWorkout:
            return inside.count
        case .reps(let id), .seconds(let id):
            return inside.reduce(0) { $0 + $1.total(of: id) }
        case .totalReps:
            return inside.reduce(0) { $0 + $1.totalReps }
        case .trainingDays:
            return GameCalendar.trainingDays(inside, in: interval, calendar)
        case .bodyLog:
            return bodyLogs.filter { $0.date >= interval.start && $0.date < interval.end }.count
        case .singleSet(let id):
            return inside.flatMap(\.sets).filter { $0.exerciseID == id }.map(\.value).max() ?? 0
        }
    }

    /// The next unclaimed step of a chain, as a quest. Nil when the chain is finished.
    public static func nextStep(of chain: QuestChain, board: QuestBoard) -> Quest? {
        let done = board.chainSteps[chain.id] ?? 0
        guard done < chain.steps.count else { return nil }
        let target = chain.steps[done]
        return Quest(id: "chain-\(chain.id)-\(done)",
                     title: "\(chain.name) \(done + 1): \(describe(chain.goal, target: target))",
                     goal: chain.goal, target: target,
                     xp: GameConfig.chainStepXP * (done + 1), scope: .chain)
    }

    /// Plain words for a goal, for example "Do 40 squats".
    public static func describe(_ goal: QuestGoal, target: Int) -> String {
        switch goal {
        case .anyWorkout: return target == 1 ? "Finish a workout" : "Finish \(target) workouts"
        case .reps(let id): return "Do \(target) \(ExerciseCatalog.name(id).lowercased())"
        case .seconds(let id): return "\(ExerciseCatalog.name(id)) for \(target) s in total"
        case .totalReps: return "Do \(target) reps of anything"
        case .trainingDays: return "Train on \(target) days"
        case .bodyLog: return "Log your body weight"
        case .singleSet(let id): return "\(ExerciseCatalog.name(id)): \(target) in one set"
        }
    }

    // MARK: Making quests

    /// Today's 3 quests. The same day always gives the same quests.
    public static func makeDaily(dayKey: String, best: [String: Int], isMinor: Bool) -> [Quest] {
        var rng = SeededGenerator(text: dayKey)
        var quests = [Quest(id: "d-\(dayKey)-any", title: describe(.anyWorkout, target: 1),
                            goal: .anyWorkout, target: 1, xp: GameConfig.dailyAnyWorkoutXP, scope: .daily)]
        // Prefer exercises you've done; a new player gets simple starter ones.
        let done = ExerciseCatalog.all.filter { best[$0.id] != nil }
        let pool = done.count >= 2 ? done
            : ["squat", "knee_pushup", "plank", "jump_rope"].compactMap(ExerciseCatalog.find)
        for exercise in pool.shuffled(using: &rng).prefix(2) {
            let target = dailyTarget(exercise, best: best[exercise.id], isMinor: isMinor)
            let goal: QuestGoal = exercise.kind == .reps ? .reps(exercise: exercise.id) : .seconds(exercise: exercise.id)
            quests.append(Quest(id: "d-\(dayKey)-\(exercise.id)", title: describe(goal, target: target),
                                goal: goal, target: target, xp: GameConfig.dailyQuestXP, scope: .daily))
        }
        return quests
    }

    /// A daily total: about two sets' worth, never above the exercise's limits.
    static func dailyTarget(_ exercise: Exercise, best: Int?, isMinor: Bool) -> Int {
        let perSet = max(exercise.startTarget, best ?? 0)
        return min(2 * perSet, 2 * Planner.cap(for: exercise, isMinor: isMinor))
    }

    /// This week's quests: train on your target days, a reps goal, and one body log.
    public static func makeWeekly(weekKey: String, weeklyTarget: Int, lastWeekReps: Int) -> [Quest] {
        // 10% more than last week, rounded up to a tidy number, and at least 150.
        let reps = max(150, (Int(Double(lastWeekReps) * 1.1) + 9) / 10 * 10)
        return [
            Quest(id: "w-\(weekKey)-days", title: describe(.trainingDays, target: weeklyTarget),
                  goal: .trainingDays, target: weeklyTarget, xp: GameConfig.weeklyDaysQuestXP, scope: .weekly),
            Quest(id: "w-\(weekKey)-reps", title: describe(.totalReps, target: reps),
                  goal: .totalReps, target: reps, xp: GameConfig.weeklyRepsQuestXP, scope: .weekly),
            Quest(id: "w-\(weekKey)-body", title: describe(.bodyLog, target: 1),
                  goal: .bodyLog, target: 1, xp: GameConfig.weeklyBodyLogQuestXP, scope: .weekly),
        ]
    }

    /// This week's boss.
    /// Adults: beat your best single set of one exercise by a little.
    /// Under 18: no all-out max attempts. The boss is a steady weekly total instead.
    public static func makeBoss(weekKey: String, best: [String: Int], isMinor: Bool) -> Quest {
        var rng = SeededGenerator(text: "boss-" + weekKey)
        let candidates = ExerciseCatalog.all.filter { (best[$0.id] ?? 0) > 0 }
        guard let exercise = candidates.randomElement(using: &rng), let record = best[exercise.id] else {
            return Quest(id: "b-\(weekKey)-start", title: "Boss: the First Climb. Do 200 reps this week",
                         goal: .totalReps, target: 200, xp: GameConfig.bossXP, scope: .boss)
        }
        if isMinor {
            let target = record * 6
            let goal: QuestGoal = exercise.kind == .reps ? .reps(exercise: exercise.id) : .seconds(exercise: exercise.id)
            return Quest(id: "b-\(weekKey)-\(exercise.id)", title: "Boss: \(describe(goal, target: target)) this week",
                         goal: goal, target: target, xp: GameConfig.bossXP, scope: .boss)
        }
        let target = record + (exercise.kind == .reps ? 1 : 5)
        return Quest(id: "b-\(weekKey)-\(exercise.id)",
                     title: "Boss: beat your \(exercise.name.lowercased()) record (\(exercise.kind.format(target)) in one set)",
                     goal: .singleSet(exercise: exercise.id), target: target, xp: GameConfig.bossXP, scope: .boss)
    }
}

/// A random number generator that always gives the same numbers for the same text.
/// Used so a day's quests stay the same all day.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(text: String) {
        // djb2 hash: simple and stable on every device (Swift's own hashValue changes each launch).
        var hash: UInt64 = 5381
        for byte in text.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        state = hash
    }

    // SplitMix64: a small, well-known generator.
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
