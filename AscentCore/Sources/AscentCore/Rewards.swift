import Foundation

/// Numbers that unlock rewards. All of them only ever go up,
/// so a reward, once unlocked, stays unlocked.
public struct Milestones: Equatable {
    public var level = 1
    public var workouts = 0
    public var totalReps = 0
    public var records = 0
    public var bestStreakWeeks = 0
    public var bossesBeaten = 0
    public var bodyLogs = 0

    public init() {}

    public init(save: SaveData) {
        level = save.hero?.level ?? 1
        workouts = save.workouts.count
        totalReps = save.workouts.reduce(0) { $0 + $1.totalReps }
        records = save.workouts.reduce(0) { $0 + $1.newRecords.count }
        bestStreakWeeks = save.streak.bestWeeks
        bossesBeaten = save.quests.bossesBeaten
        bodyLogs = save.bodyLogs.count
    }
}

/// Something you can unlock: a title, an avatar emblem, a color theme or a badge.
public struct Reward: Identifiable, Equatable {
    public enum Kind: String { case title, gear, theme, badge }

    public let id: String
    public let kind: Kind
    public let name: String
    /// How to unlock it, in plain words.
    public let how: String
    /// SF Symbol (gear and badges), or a color name (themes).
    public let symbol: String
    let isUnlocked: (Milestones) -> Bool

    public func unlocked(_ m: Milestones) -> Bool { isUnlocked(m) }

    public static func == (a: Reward, b: Reward) -> Bool { a.id == b.id }
}

public enum Rewards {
    public static let defaultTitleID = "title-novice"
    public static let defaultThemeID = "theme-gold"

    public static let all: [Reward] = titles + gear + themes + badges

    public static let titles: [Reward] = [
        Reward(id: defaultTitleID, kind: .title, name: "the Novice", how: "Start your journey", symbol: "") { _ in true },
        Reward(id: "title-steady", kind: .title, name: "the Steady", how: "Reach a 4-week streak", symbol: "") { $0.bestStreakWeeks >= 4 },
        Reward(id: "title-breaker", kind: .title, name: "Record Breaker", how: "Beat 10 personal records", symbol: "") { $0.records >= 10 },
        Reward(id: "title-slayer", kind: .title, name: "Boss Slayer", how: "Beat 3 bosses", symbol: "") { $0.bossesBeaten >= 3 },
        Reward(id: "title-unbroken", kind: .title, name: "the Unbroken", how: "Reach level 10", symbol: "") { $0.level >= 10 },
        Reward(id: "title-iron", kind: .title, name: "Iron Will", how: "Reach a 12-week streak", symbol: "") { $0.bestStreakWeeks >= 12 },
        Reward(id: "title-centurion", kind: .title, name: "Centurion", how: "Finish 100 workouts", symbol: "") { $0.workouts >= 100 },
        Reward(id: "title-legend", kind: .title, name: "the Legend", how: "Reach level 25", symbol: "") { $0.level >= 25 },
    ]

    /// Avatar gear: an emblem shown on your avatar ring.
    public static let gear: [Reward] = [
        Reward(id: "gear-leaf", kind: .gear, name: "Leaf", how: "Reach level 3", symbol: "leaf.fill") { $0.level >= 3 },
        Reward(id: "gear-bolt", kind: .gear, name: "Bolt", how: "Reach level 5", symbol: "bolt.fill") { $0.level >= 5 },
        Reward(id: "gear-flame", kind: .gear, name: "Flame", how: "Reach level 8", symbol: "flame.fill") { $0.level >= 8 },
        Reward(id: "gear-shield", kind: .gear, name: "Shield", how: "Reach level 12", symbol: "shield.fill") { $0.level >= 12 },
        Reward(id: "gear-star", kind: .gear, name: "Star", how: "Reach level 16", symbol: "star.fill") { $0.level >= 16 },
        Reward(id: "gear-crown", kind: .gear, name: "Crown", how: "Reach level 20", symbol: "crown.fill") { $0.level >= 20 },
    ]

    /// Color themes. `symbol` holds the theme's color name, read by the app.
    public static let themes: [Reward] = [
        Reward(id: defaultThemeID, kind: .theme, name: "Gold", how: "Start your journey", symbol: "gold") { _ in true },
        Reward(id: "theme-teal", kind: .theme, name: "Teal", how: "Reach level 4", symbol: "teal") { $0.level >= 4 },
        Reward(id: "theme-violet", kind: .theme, name: "Violet", how: "Reach level 7", symbol: "violet") { $0.level >= 7 },
        Reward(id: "theme-ember", kind: .theme, name: "Ember", how: "Beat 2 bosses", symbol: "ember") { $0.bossesBeaten >= 2 },
        Reward(id: "theme-ice", kind: .theme, name: "Ice", how: "Reach an 8-week streak", symbol: "ice") { $0.bestStreakWeeks >= 8 },
    ]

    public static let badges: [Reward] = [
        Reward(id: "badge-first", kind: .badge, name: "First Step", how: "Finish your first workout", symbol: "figure.walk") { $0.workouts >= 1 },
        Reward(id: "badge-10", kind: .badge, name: "Ten Down", how: "Finish 10 workouts", symbol: "10.circle.fill") { $0.workouts >= 10 },
        Reward(id: "badge-50", kind: .badge, name: "Fifty Strong", how: "Finish 50 workouts", symbol: "50.circle.fill") { $0.workouts >= 50 },
        Reward(id: "badge-record", kind: .badge, name: "New Best", how: "Beat a personal record", symbol: "trophy.fill") { $0.records >= 1 },
        Reward(id: "badge-1k", kind: .badge, name: "1,000 Reps", how: "Do 1,000 reps in total", symbol: "repeat.circle.fill") { $0.totalReps >= 1000 },
        Reward(id: "badge-10k", kind: .badge, name: "10,000 Reps", how: "Do 10,000 reps in total", symbol: "repeat.circle.fill") { $0.totalReps >= 10000 },
        Reward(id: "badge-streak4", kind: .badge, name: "Month Strong", how: "Reach a 4-week streak", symbol: "calendar") { $0.bestStreakWeeks >= 4 },
        Reward(id: "badge-boss", kind: .badge, name: "Boss Down", how: "Beat your first boss", symbol: "bolt.shield.fill") { $0.bossesBeaten >= 1 },
        Reward(id: "badge-level10", kind: .badge, name: "Double Digits", how: "Reach level 10", symbol: "arrow.up.circle.fill") { $0.level >= 10 },
        Reward(id: "badge-body", kind: .badge, name: "Check-in", how: "Log your body weight", symbol: "scalemass.fill") { $0.bodyLogs >= 1 },
    ]

    public static func find(_ id: String?) -> Reward? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    /// Rewards unlocked in `after` that were still locked in `before`.
    public static func newlyUnlocked(before: Milestones, after: Milestones) -> [Reward] {
        all.filter { !$0.unlocked(before) && $0.unlocked(after) }
    }
}
