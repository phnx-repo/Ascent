import XCTest
@testable import AscentCore

final class CoachTests: XCTestCase {
    func testPainWordsAreCaught() {
        XCTAssertTrue(CoachSafety.mentionsPain("my knee HURTS when I squat"))
        XCTAssertTrue(CoachSafety.mentionsPain("I think I sprained my wrist"))
        XCTAssertTrue(CoachSafety.mentionsPain("sharp pain."))
        XCTAssertFalse(CoachSafety.mentionsPain("what should I train today?"))
        XCTAssertFalse(CoachSafety.mentionsPain("painting my room later")) // whole words only
    }

    func testPlanNumbersArePulledIntoSafeLimits() throws {
        let text = """
        {"title":"Big day","note":"Go!","exercises":[
          {"id":"squat","sets":40,"target":5000},
          {"id":"squat","sets":3,"target":10},
          {"id":"made_up","sets":3,"target":10},
          {"id":"plank","sets":0,"target":-4}]}
        """
        let plan = try XCTUnwrap(CoachParser.plan(from: text, history: [], isMinor: false))
        XCTAssertEqual(plan.exercises.map(\.exerciseID), ["squat", "plank"]) // duplicate and fake dropped
        XCTAssertEqual(plan.exercises[0].sets, GameConfig.coachMaxSets)
        // No history: never more than the beginner target.
        XCTAssertEqual(plan.exercises[0].target, ExerciseCatalog.find("squat")!.startTarget)
        XCTAssertEqual(plan.exercises[1].sets, 1)
        XCTAssertEqual(plan.exercises[1].target, 1)
        XCTAssertTrue(plan.fromCoach)
    }

    func testPlanRaiseIsLimitedByYourBest() throws {
        let history = [WorkoutSession(date: T.monday, sets: [LoggedSet(exerciseID: "pushup", value: 20)], durationSeconds: 0)]
        let text = #"{"exercises":[{"id":"pushup","sets":3,"target":40}]}"#
        let plan = try XCTUnwrap(CoachParser.plan(from: text, history: history, isMinor: false))
        XCTAssertEqual(plan.exercises[0].target, 23) // 20 x 1.15
    }

    func testBrokenPlanGivesNothing() {
        XCTAssertNil(CoachParser.plan(from: "sorry, I can't", history: [], isMinor: false))
        XCTAssertNil(CoachParser.plan(from: #"{"exercises":[]}"#, history: [], isMinor: false))
    }

    func testQuestsGetAppXPNotAIXP() {
        let text = """
        ```json
        {"quests":[{"type":"reps","exercise":"squat","target":30,"xp":99999},
                   {"type":"seconds","exercise":"squat","target":30},
                   {"type":"seconds","exercise":"plank","target":100000},
                   {"type":"reps","exercise":"pushup","target":10}]}
        ```
        """
        let quests = CoachParser.dailyQuests(from: text, dayKey: "2026-12-21", best: [:], isMinor: false)
        XCTAssertEqual(quests.count, 2) // wrong unit dropped, max 2
        XCTAssertEqual(quests[0].xp, GameConfig.dailyQuestXP)
        XCTAssertEqual(quests[1].target, 2 * ExerciseCatalog.find("plank")!.maxTarget)
        XCTAssertTrue(quests.allSatisfy(\.fromCoach))
    }

    func testReplyFallsBackToPlainText() {
        XCTAssertEqual(CoachParser.reply(from: #"{"reply":"Nice work!"}"#), "Nice work!")
        XCTAssertEqual(CoachParser.reply(from: "  Keep going  "), "Keep going")
        XCTAssertNil(CoachParser.reply(from: "   "))
    }

    func testContextLeavesOutNameAndBirthday() {
        let save = T.adultSave()
        let text = CoachContext.summary(save, now: T.monday, calendar: T.calendar)
        XCTAssertFalse(text.contains("Zed"))
        XCTAssertFalse(text.contains("2000"))
        XCTAssertTrue(text.contains("\"age\":26"))
    }
}
