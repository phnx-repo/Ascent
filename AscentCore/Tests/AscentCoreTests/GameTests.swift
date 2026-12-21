import XCTest
@testable import AscentCore

final class GameTests: XCTestCase {
    func testCreateHeroMakesQuestsAndAPlan() {
        let save = T.adultSave()
        XCTAssertEqual(save.hero?.name, "Zed")
        XCTAssertEqual(save.quests.daily.count, 3)
        XCTAssertEqual(save.quests.weekly.count, 3)
        XCTAssertNotNil(save.quests.boss)
        XCTAssertFalse(save.nextPlan?.exercises.isEmpty ?? true)
    }

    func testFinishingAWorkoutPaysXP() throws {
        var save = T.adultSave()
        let result = try XCTUnwrap(T.workout(&save, at: T.monday, [("squat", 15), ("squat", 15)]))
        XCTAssertEqual(result.finishXP, GameConfig.finishWorkoutXP)
        XCTAssertEqual(result.workXP, 30)
        XCTAssertEqual(result.totalXP, 80)
        XCTAssertEqual(save.hero?.totalXP, 80)
        XCTAssertEqual(save.workouts.count, 1)
        XCTAssertNil(save.inProgress)
        // First workout of the day: Discipline grows.
        XCTAssertEqual(result.statGain[.discipline], GameConfig.disciplinePerWorkoutDay)
        XCTAssertEqual(result.unlocked.contains("badge-first"), true)
    }

    func testEmptyWorkoutPaysNothing() {
        var save = T.adultSave()
        save.startWorkout(now: T.monday, calendar: T.calendar)
        XCTAssertNil(save.finishWorkout(now: T.monday, calendar: T.calendar))
        XCTAssertEqual(save.hero?.totalXP, 0)
    }

    func testBadSetsAreIgnored() {
        var save = T.adultSave()
        save.startWorkout(now: T.monday, calendar: T.calendar)
        save.logSet(LoggedSet(exerciseID: "squat", value: 0))
        save.logSet(LoggedSet(exerciseID: "squat", value: -5))
        save.logSet(LoggedSet(exerciseID: "not-real", value: 10))
        XCTAssertEqual(save.inProgress?.sets, [])
    }

    func testDailyWorkCapStopsFarming() throws {
        var save = T.adultSave()
        let first = try XCTUnwrap(T.workout(&save, at: T.monday, [("squat", 60), ("squat", 60)]))
        XCTAssertEqual(first.workXP, 120)
        let second = try XCTUnwrap(T.workout(&save, at: T.monday.addingTimeInterval(3600), [("squat", 60)]))
        XCTAssertEqual(second.workXP, GameConfig.dailyWorkXPCap - 120)
        XCTAssertTrue(second.hitDailyCap)
        // Second workout the same day: no extra Discipline.
        XCTAssertNil(second.statGain[.discipline])
        // Next day the cap resets.
        let tuesday = try XCTUnwrap(T.workout(&save, at: T.day(2026, 12, 22), [("squat", 60)]))
        XCTAssertEqual(tuesday.workXP, 60)
    }

    func testRecordsPayBonus() throws {
        var save = T.adultSave()
        T.workout(&save, at: T.monday, [("pushup", 8)])
        let result = try XCTUnwrap(T.workout(&save, at: T.day(2026, 12, 22), [("pushup", 10)]))
        XCTAssertEqual(result.records, ["pushup"])
        XCTAssertEqual(result.recordXP, GameConfig.recordXP)
    }

    func testDeleteWorkoutTakesXPBack() throws {
        var save = T.adultSave()
        T.workout(&save, at: T.monday, [("squat", 20)])
        let id = try XCTUnwrap(save.workouts.first?.id)
        save.deleteWorkout(id)
        XCTAssertEqual(save.hero?.totalXP, 0)
        XCTAssertEqual(save.hero?.statXP.values.reduce(0, +), 0)
        XCTAssertTrue(save.workouts.isEmpty)
    }

    func testLevelUpIsReported() throws {
        var save = T.adultSave()
        save.hero?.totalXP = 140
        let result = try XCTUnwrap(T.workout(&save, at: T.monday, [("squat", 10)]))
        XCTAssertTrue(result.leveledUp)
        XCTAssertEqual(result.levelAfter, 2)
    }

    // MARK: Quests

    func testDailyQuestsStayTheSameAllDay() {
        var a = T.adultSave()
        let morning = a.quests.daily
        a.refresh(now: T.monday.addingTimeInterval(3600 * 8), calendar: T.calendar)
        XCTAssertEqual(a.quests.daily, morning)
        a.refresh(now: T.day(2026, 12, 22), calendar: T.calendar)
        XCTAssertNotEqual(a.quests.daily.map(\.id), morning.map(\.id))
    }

    func testClaimNeedsTheWorkDoneAndOnlyPaysOnce() throws {
        var save = T.adultSave()
        let quest = try XCTUnwrap(save.quests.daily.first { $0.goal == .anyWorkout })
        XCTAssertNil(save.claimQuest(quest.id, now: T.monday, calendar: T.calendar))
        T.workout(&save, at: T.monday, [("squat", 10)])
        let xpBefore = save.hero?.totalXP ?? 0
        let claim = try XCTUnwrap(save.claimQuest(quest.id, now: T.monday, calendar: T.calendar))
        XCTAssertEqual(claim.xp, GameConfig.dailyAnyWorkoutXP)
        XCTAssertEqual(save.hero?.totalXP, xpBefore + GameConfig.dailyAnyWorkoutXP)
        XCTAssertNil(save.claimQuest(quest.id, now: T.monday, calendar: T.calendar))
    }

    func testChainStepAdvances() throws {
        var save = T.adultSave()
        let step = try XCTUnwrap(save.chainQuests.first { $0.id.hasPrefix("chain-steady-") })
        XCTAssertEqual(step.target, 5)
        for d in 21...25 { T.workout(&save, at: T.day(2026, 12, d), [("squat", 10)]) }
        XCTAssertNotNil(save.claimQuest(step.id, now: T.day(2026, 12, 25), calendar: T.calendar))
        let next = try XCTUnwrap(save.chainQuests.first { $0.id.hasPrefix("chain-steady-") })
        XCTAssertEqual(next.target, 20)
    }

    func testAdultBossIsARecordAndMinorBossIsNot() {
        var adult = T.adultSave()
        T.workout(&adult, at: T.monday, [("pushup", 10)])
        adult.refresh(now: T.day(2026, 12, 28), calendar: T.calendar)
        XCTAssertEqual(adult.quests.boss?.goal, .singleSet(exercise: "pushup"))
        XCTAssertEqual(adult.quests.boss?.target, 11)

        var minor = T.minorSave()
        T.workout(&minor, at: T.monday, [("pushup", 10)])
        minor.refresh(now: T.day(2026, 12, 28), calendar: T.calendar)
        if case .singleSet = minor.quests.boss?.goal { XCTFail("Under 18 must not get max-effort bosses") }
    }

    func testBossClaimCountsForRewards() throws {
        var save = T.adultSave()
        T.workout(&save, at: T.monday, [("pushup", 10)])
        save.refresh(now: T.day(2026, 12, 28), calendar: T.calendar)
        let boss = try XCTUnwrap(save.quests.boss)
        T.workout(&save, at: T.day(2026, 12, 29), [("pushup", 11)])
        let claim = try XCTUnwrap(save.claimQuest(boss.id, now: T.day(2026, 12, 29), calendar: T.calendar))
        XCTAssertEqual(save.quests.bossesBeaten, 1)
        XCTAssertTrue(claim.unlocked.contains("badge-boss"))
    }

    func testCoachQuestsKeepClaimedOnes() {
        var save = T.adultSave()
        let coach = [Quest(id: "c1", title: "x", goal: .reps(exercise: "squat"), target: 20, xp: 20, scope: .daily, fromCoach: true)]
        save.useCoachDailyQuests(coach)
        XCTAssertEqual(save.quests.daily.count, 2)
        XCTAssertEqual(save.quests.daily.first?.goal, .anyWorkout)
        XCTAssertEqual(save.quests.daily.last?.id, "c1")
    }

    // MARK: Body and chat

    func testEmptyBodyLogIsIgnored() {
        var save = T.adultSave()
        save.addBodyLog(BodyLog(date: T.monday))
        XCTAssertTrue(save.bodyLogs.isEmpty)
        save.addBodyLog(BodyLog(date: T.monday, weightKg: 70))
        XCTAssertEqual(save.bodyLogs.count, 1)
    }

    func testChatIsTrimmed() {
        var save = T.adultSave()
        for i in 0..<(GameConfig.maxChatLines + 5) {
            save.addChat(ChatMessage(role: .me, text: "\(i)", date: T.monday))
        }
        XCTAssertEqual(save.chat.count, GameConfig.maxChatLines)
        XCTAssertEqual(save.chat.first?.text, "5")
    }

    func testCoachIsNeverAllowedUnder18() {
        XCTAssertTrue(T.adultSave().coachAllowed(now: T.monday, calendar: T.calendar))
        XCTAssertFalse(T.minorSave().coachAllowed(now: T.monday, calendar: T.calendar))
        var off = T.adultSave()
        off.settings.coachEnabled = false
        XCTAssertFalse(off.coachAllowed(now: T.monday, calendar: T.calendar))
    }
}
