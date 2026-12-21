import Foundation

/// The player's hero. It is saved on the phone as part of `SaveData`.
public struct HeroProfile: Codable, Equatable {
    public var name: String
    /// Used only to work out the age. It never leaves the phone.
    public var birthDate: Date
    public var level: Int

    public init(name: String, birthDate: Date, level: Int = GameConfig.startingLevel) {
        self.name = name
        self.birthDate = birthDate
        self.level = level
    }

    /// Age in whole years on the given day.
    public func age(on day: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.year], from: birthDate, to: day).year ?? 0
    }

    /// True for heroes under `GameConfig.adultAge`.
    /// Later phases use this for lighter workouts and to keep the AI off.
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
