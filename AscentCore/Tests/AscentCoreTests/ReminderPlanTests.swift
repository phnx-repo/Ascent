import XCTest
@testable import AscentCore

final class ReminderPlanTests: XCTestCase {
    func testDailySkipsTodayAfterTraining() {
        let morning = T.day(2026, 12, 21, hour: 9)
        let notTrained = ReminderPlan.dailyDates(now: morning, trainedToday: false, hour: 18, minute: 0, calendar: T.calendar)
        XCTAssertEqual(notTrained.count, 7)
        XCTAssertEqual(notTrained.first, T.day(2026, 12, 21, hour: 18))
        let trained = ReminderPlan.dailyDates(now: morning, trainedToday: true, hour: 18, minute: 0, calendar: T.calendar)
        XCTAssertEqual(trained.count, 6)
        XCTAssertEqual(trained.first, T.day(2026, 12, 22, hour: 18))
    }

    func testBehindNudgeLandsOnTheLastPossibleDay() {
        // Monday, nothing done, target 4: must start by Thursday (Thu, Fri, Sat, Sun).
        let date = ReminderPlan.behindDate(now: T.monday, workouts: [], weeklyTarget: 4,
                                           hour: 18, minute: 0, calendar: T.calendar)
        XCTAssertEqual(date, T.day(2026, 12, 24, hour: 18))
    }

    func testNoBehindNudgeWhenOnTrack() {
        var save = T.adultSave()
        for d in 21...24 { T.workout(&save, at: T.day(2026, 12, d), [("squat", 10)]) }
        XCTAssertNil(ReminderPlan.behindDate(now: T.day(2026, 12, 24, hour: 12), workouts: save.workouts,
                                             weeklyTarget: 4, hour: 18, minute: 0, calendar: T.calendar))
    }
}
