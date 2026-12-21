import Foundation

/// Where you are inside your current level.
public struct LevelProgress: Equatable {
    public let level: Int
    /// XP earned since reaching this level.
    public let intoLevel: Int
    /// XP this level needs in total to reach the next one.
    public let needed: Int

    /// 0 to 1, for the XP ring.
    public var fraction: Double { needed > 0 ? Double(intoLevel) / Double(needed) : 0 }
}

/// Your class comes from what you trained most in the last few weeks.
public enum HeroClass: String, Codable, CaseIterable {
    case adventurer, brawler, climber, titan, monk, sprinter, acrobat

    public var name: String { rawValue.capitalized }

    public var detail: String {
        switch self {
        case .adventurer: return "A bit of everything. Train one area more to find your path."
        case .brawler: return "Mostly pushing: push-ups and their cousins."
        case .climber: return "Mostly pulling: pull-ups, hangs and rows."
        case .titan: return "Mostly legs: squats, lunges and bridges."
        case .monk: return "Mostly core: planks and holds."
        case .sprinter: return "Mostly cardio: rope, burpees and climbers."
        case .acrobat: return "Mostly mobility: stretches and deep holds."
        }
    }

    /// SF Symbol shown in the avatar ring.
    public var symbol: String {
        switch self {
        case .adventurer: return "figure.walk"
        case .brawler: return "figure.boxing"
        case .climber: return "figure.climbing"
        case .titan: return "figure.strengthtraining.functional"
        case .monk: return "figure.mind.and.body"
        case .sprinter: return "figure.run"
        case .acrobat: return "figure.flexibility"
        }
    }

    static func from(_ group: MuscleGroup) -> HeroClass {
        switch group {
        case .push: return .brawler
        case .pull: return .climber
        case .legs: return .titan
        case .core: return .monk
        case .cardio: return .sprinter
        case .mobility: return .acrobat
        }
    }
}

public enum Progression {
    // MARK: Levels

    /// XP needed to go from `level` to `level + 1`.
    public static func xpToNext(level: Int) -> Int {
        GameConfig.levelBaseXP + GameConfig.levelStepXP * (max(1, level) - 1)
    }

    /// Turns total XP into a level, plus progress inside that level.
    public static func level(forTotalXP totalXP: Int) -> LevelProgress {
        var level = 1
        var left = max(0, totalXP)
        while left >= xpToNext(level: level) {
            left -= xpToNext(level: level)
            level += 1
        }
        return LevelProgress(level: level, intoLevel: left, needed: xpToNext(level: level))
    }

    // MARK: Stats

    /// A stat's shown value. It grows fast at first, then slower.
    public static func statValue(xp: Int) -> Int {
        1 + Int((Double(max(0, xp)) / GameConfig.statXPDivisor).squareRoot())
    }

    /// The stat XP needed to show `value` (the opposite of statValue).
    public static func statXPNeeded(for value: Int) -> Int {
        let steps = Double(max(0, value - 1))
        return Int((steps * steps * GameConfig.statXPDivisor).rounded(.up))
    }

    // MARK: Work and records

    /// Work XP for some sets, before the daily cap.
    public static func workXP(for sets: [LoggedSet]) -> Int {
        sets.reduce(0) { $0 + workXP(for: $1) }
    }

    static func workXP(for set: LoggedSet) -> Int {
        guard let exercise = ExerciseCatalog.find(set.exerciseID), set.value > 0 else { return 0 }
        switch exercise.kind {
        case .reps: return set.value * GameConfig.xpPerRep
        case .seconds: return set.value / GameConfig.secondsPerXP
        }
    }

    /// Stat XP from some sets. Each set's work XP is split between the exercise's stats.
    public static func statXP(for sets: [LoggedSet]) -> [Stat: Int] {
        var result: [Stat: Double] = [:]
        for set in sets {
            guard let exercise = ExerciseCatalog.find(set.exerciseID) else { continue }
            let xp = Double(workXP(for: set))
            for (stat, share) in exercise.stats {
                result[stat, default: 0] += xp * share
            }
        }
        return result.mapValues { Int($0.rounded()) }
    }

    /// Your best single set for each exercise, across the given workouts.
    public static func bestSets(in workouts: [WorkoutSession]) -> [String: Int] {
        var best: [String: Int] = [:]
        for set in workouts.flatMap(\.sets) {
            best[set.exerciseID] = max(best[set.exerciseID] ?? 0, set.value)
        }
        return best
    }

    /// Exercises where `sets` beat an existing best. Doing an exercise for the
    /// first time is not a record (otherwise every new exercise would pay out).
    public static func newRecords(_ sets: [LoggedSet], previousBest: [String: Int]) -> [String] {
        var records: [String] = []
        for set in sets where !records.contains(set.exerciseID) {
            if let old = previousBest[set.exerciseID], set.value > old {
                records.append(set.exerciseID)
            }
        }
        return records
    }

    // MARK: Class

    /// Picks your class from the last `GameConfig.classWindowDays` days of training.
    public static func heroClass(workouts: [WorkoutSession], now: Date, calendar: Calendar) -> HeroClass {
        guard let from = calendar.date(byAdding: .day, value: -GameConfig.classWindowDays, to: now) else {
            return .adventurer
        }
        var volume: [MuscleGroup: Int] = [:]
        for workout in workouts where workout.date >= from && workout.date <= now {
            for set in workout.sets {
                guard let exercise = ExerciseCatalog.find(set.exerciseID) else { continue }
                // Count each set as at least 1, so short holds still count.
                volume[exercise.group, default: 0] += max(1, workXP(for: set))
            }
        }
        let total = volume.values.reduce(0, +)
        guard total > 0, let top = volume.max(by: { $0.value < $1.value }) else { return .adventurer }
        return Double(top.value) / Double(total) >= GameConfig.classMinShare ? HeroClass.from(top.key) : .adventurer
    }
}
