import XCTest
@testable import AscentCore

final class ProgressionTests: XCTestCase {
    func testLevelCurveGetsSlower() {
        XCTAssertEqual(Progression.xpToNext(level: 1), 150)
        XCTAssertEqual(Progression.xpToNext(level: 2), 200)
        XCTAssertGreaterThan(Progression.xpToNext(level: 10), Progression.xpToNext(level: 9))
    }

    func testLevelFromTotalXP() {
        XCTAssertEqual(Progression.level(forTotalXP: 0), LevelProgress(level: 1, intoLevel: 0, needed: 150))
        XCTAssertEqual(Progression.level(forTotalXP: 149).level, 1)
        XCTAssertEqual(Progression.level(forTotalXP: 150), LevelProgress(level: 2, intoLevel: 0, needed: 200))
        XCTAssertEqual(Progression.level(forTotalXP: 360), LevelProgress(level: 3, intoLevel: 10, needed: 250))
        XCTAssertEqual(Progression.level(forTotalXP: -50).level, 1)
    }

    func testStatValueGrowsSlower() {
        XCTAssertEqual(Progression.statValue(xp: 0), 1)
        XCTAssertEqual(Progression.statValue(xp: 20), 2)
        XCTAssertEqual(Progression.statValue(xp: 80), 3)
        XCTAssertEqual(Progression.statValue(xp: 2000), 11)
    }

    func testWorkXPCountsRepsAndSeconds() {
        let sets = [LoggedSet(exerciseID: "squat", value: 15),      // 15 reps = 15 XP
                    LoggedSet(exerciseID: "plank", value: 30),      // 30 s = 6 XP
                    LoggedSet(exerciseID: "unknown", value: 999)]   // ignored
        XCTAssertEqual(Progression.workXP(for: sets), 21)
    }

    func testStatXPIsSplitBetweenStats() {
        // Squats: 60% strength, 40% endurance.
        let gain = Progression.statXP(for: [LoggedSet(exerciseID: "squat", value: 10)])
        XCTAssertEqual(gain[.strength], 6)
        XCTAssertEqual(gain[.endurance], 4)
        XCTAssertNil(gain[.discipline])
    }

    func testFirstTimeIsNotARecord() {
        let sets = [LoggedSet(exerciseID: "squat", value: 20), LoggedSet(exerciseID: "pushup", value: 9)]
        XCTAssertEqual(Progression.newRecords(sets, previousBest: ["pushup": 8]), ["pushup"])
        XCTAssertEqual(Progression.newRecords(sets, previousBest: ["pushup": 9]), [])
    }

    func testClassFollowsWhatYouTrainMost() {
        var save = T.adultSave()
        XCTAssertEqual(Progression.heroClass(workouts: save.workouts, now: T.monday, calendar: T.calendar), .adventurer)
        T.workout(&save, at: T.monday, [("pullup", 5), ("pullup", 5), ("band_row", 15), ("squat", 5)])
        XCTAssertEqual(Progression.heroClass(workouts: save.workouts, now: T.monday, calendar: T.calendar), .climber)
        // 2 months later, old training no longer counts.
        let later = T.day(2027, 2, 22)
        XCTAssertEqual(Progression.heroClass(workouts: save.workouts, now: later, calendar: T.calendar), .adventurer)
    }

    func testStatXPNeededMatchesStatValue() {
        for value in 1...30 {
            let xp = Progression.statXPNeeded(for: value)
            XCTAssertEqual(Progression.statValue(xp: xp), value, "value \(value)")
            if xp > 0 { XCTAssertEqual(Progression.statValue(xp: xp - 1), value - 1, "value \(value)") }
        }
    }
}
