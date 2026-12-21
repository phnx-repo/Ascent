import Foundation
@testable import AscentCore

/// Shared helpers: a fixed UTC calendar and easy dates, so tests run the same everywhere.
enum T {
    static let calendar = GameCalendar.make(timeZone: TimeZone(identifier: "UTC")!)

    /// A date at the given hour (UTC). 2026-12-21 is a Monday.
    static func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    static let monday = day(2026, 12, 21)

    /// A save with an adult hero (born 2000).
    static func adultSave() -> SaveData {
        var save = SaveData()
        _ = save.createHero(name: "Zed", birthDate: day(2000, 1, 1), now: monday, calendar: calendar)
        return save
    }

    /// A save with a 15-year-old hero.
    static func minorSave() -> SaveData {
        var save = SaveData()
        _ = save.createHero(name: "Kid", birthDate: day(2011, 6, 1), now: monday, calendar: calendar)
        return save
    }

    /// Does a whole workout of the given sets at `date`, and returns what it paid.
    @discardableResult
    static func workout(_ save: inout SaveData, at date: Date, _ sets: [(String, Int)]) -> WorkoutResult? {
        save.startWorkout(now: date.addingTimeInterval(-1800), calendar: calendar)
        for (id, value) in sets { save.logSet(LoggedSet(exerciseID: id, value: value)) }
        return save.finishWorkout(now: date, calendar: calendar)
    }
}
