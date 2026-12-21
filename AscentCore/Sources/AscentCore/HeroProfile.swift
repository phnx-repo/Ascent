import Foundation

/// The player's hero. It is saved on the phone as part of `SaveData`.
public struct HeroProfile: Codable, Equatable {
    public var name: String
    /// Used only to work out the age. It never leaves the phone.
    public var birthDate: Date
    /// All XP ever earned. The level is worked out from this.
    public var totalXP: Int
    /// XP per stat, keyed by the stat's name (for example "strength").
    public var statXP: [String: Int]
    /// Chosen title, avatar emblem and color theme (ids from `Rewards`).
    public var titleID: String
    public var gearID: String?
    public var themeID: String

    public init(name: String, birthDate: Date) {
        self.name = name
        self.birthDate = birthDate
        self.totalXP = 0
        self.statXP = [:]
        self.titleID = Rewards.defaultTitleID
        self.gearID = nil
        self.themeID = Rewards.defaultThemeID
    }

    // Older saves (Phase 1) only had name and birthDate. Missing fields get defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        birthDate = try c.decode(Date.self, forKey: .birthDate)
        totalXP = try c.decodeIfPresent(Int.self, forKey: .totalXP) ?? 0
        statXP = try c.decodeIfPresent([String: Int].self, forKey: .statXP) ?? [:]
        titleID = try c.decodeIfPresent(String.self, forKey: .titleID) ?? Rewards.defaultTitleID
        gearID = try c.decodeIfPresent(String.self, forKey: .gearID)
        themeID = try c.decodeIfPresent(String.self, forKey: .themeID) ?? Rewards.defaultThemeID
    }

    // MARK: Level and stats

    public var levelProgress: LevelProgress { Progression.level(forTotalXP: totalXP) }
    public var level: Int { levelProgress.level }

    public func statValue(_ stat: Stat) -> Int {
        Progression.statValue(xp: statXP[stat.rawValue] ?? 0)
    }

    /// How far a stat is towards its next point, from 0 to 1 (for the little bars).
    public func statFraction(_ stat: Stat) -> Double {
        let xp = statXP[stat.rawValue] ?? 0
        let value = statValue(stat)
        let thisPoint = Progression.statXPNeeded(for: value)
        let nextPoint = Progression.statXPNeeded(for: value + 1)
        guard nextPoint > thisPoint else { return 0 }
        return min(1, max(0, Double(xp - thisPoint) / Double(nextPoint - thisPoint)))
    }

    mutating func addStatXP(_ stat: Stat, _ amount: Int) {
        statXP[stat.rawValue, default: 0] += max(0, amount)
    }

    // MARK: Age

    /// Age in whole years on the given day.
    public func age(on day: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.year], from: birthDate, to: day).year ?? 0
    }

    /// True for heroes under `GameConfig.adultAge`: lighter plans, and the AI stays off.
    public func isMinor(on day: Date = .now, calendar: Calendar = .current) -> Bool {
        age(on: day, calendar: calendar) < GameConfig.adultAge
    }

    /// Tidies a typed name (removes spaces at the ends).
    /// Returns nil if the name is empty or too long.
    public static func cleanName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= GameConfig.maxNameLength else { return nil }
        return trimmed
    }
}
