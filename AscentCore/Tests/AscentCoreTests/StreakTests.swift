import XCTest
@testable import AscentCore

final class StreakTests: XCTestCase {
    /// Trains on `days` days of the week starting at `monday`.
    private func trainWeek(_ save: inout SaveData, monday: Date, days: Int) {
        for i in 0..<days {
            T.workout(&save, at: monday.addingTimeInterval(Double(i) * 86_400), [("squat", 10)])
        }
    }

    private func week(_ n: Int) -> Date { T.monday.addingTimeInterval(Double(n) * 7 * 86_400) }

    func testThisWeekIsNeverJudgedEarly() {
        var save = T.adultSave()
        let report = save.refresh(now: T.day(2026, 12, 27, hour: 23), calendar: T.calendar)
        XCTAssertEqual(report, StreakReport())
        XCTAssertEqual(save.streak.weeks, 0)
    }

    func testHittingTheTargetGrowsTheStreak() {
        var save = T.adultSave()
        trainWeek(&save, monday: week(0), days: 4)
        let report = save.refresh(now: week(1), calendar: T.calendar)
        XCTAssertEqual(report.hitWeeks, 1)
        XCTAssertEqual(save.streak.weeks, 1)
    }

    func testRestDaysDontHurtButAShortWeekResets() {
        var save = T.adultSave()
        trainWeek(&save, monday: week(0), days: 4)   // hit (3 rest days are fine)
        trainWeek(&save, monday: week(1), days: 2)   // short, no shield
        save.refresh(now: week(2), calendar: T.calendar)
        XCTAssertEqual(save.streak.weeks, 0)
        XCTAssertEqual(save.streak.bestWeeks, 1)
    }

    func testShieldEarnedThenUsed() {
        var save = T.adultSave()
        for n in 0..<4 { trainWeek(&save, monday: week(n), days: 4) }
        save.refresh(now: week(4), calendar: T.calendar)
        XCTAssertEqual(save.streak.weeks, 4)
        XCTAssertEqual(save.streak.shields, 1)

        // A bad week: the shield saves the streak.
        let report = save.refresh(now: week(5), calendar: T.calendar)
        XCTAssertEqual(report.shieldsUsed, 1)
        XCTAssertEqual(save.streak.weeks, 4)
        XCTAssertEqual(save.streak.shields, 0)
    }

    func testTargetWeekGivesDiscipline() {
        var save = T.adultSave()
        trainWeek(&save, monday: week(0), days: 4)
        let before = save.hero?.statXP["discipline"] ?? 0
        save.refresh(now: week(1), calendar: T.calendar)
        XCTAssertEqual(save.hero?.statXP["discipline"], before + GameConfig.disciplinePerTargetWeek)
    }

    func testCheckingTwiceDoesNothingNew() {
        var save = T.adultSave()
        trainWeek(&save, monday: week(0), days: 4)
        save.refresh(now: week(1), calendar: T.calendar)
        let again = save.refresh(now: week(1).addingTimeInterval(3600), calendar: T.calendar)
        XCTAssertEqual(again, StreakReport())
        XCTAssertEqual(save.streak.weeks, 1)
    }
}
