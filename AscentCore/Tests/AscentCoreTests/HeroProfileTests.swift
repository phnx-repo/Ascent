import XCTest
@testable import AscentCore

final class HeroProfileTests: XCTestCase {
    // A fixed calendar in UTC, so the tests give the same result on any computer.
    private var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    private func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: dayOfMonth))!
    }

    func testNewHeroStartsAtLevelOne() {
        let hero = HeroProfile(name: "Zed", birthDate: day(2000, 1, 1))
        XCTAssertEqual(hero.level, 1)
        XCTAssertEqual(hero.totalXP, 0)
        XCTAssertEqual(hero.titleID, Rewards.defaultTitleID)
    }

    func testAgeTicksOverOnTheBirthday() {
        let hero = HeroProfile(name: "Zed", birthDate: day(2008, 12, 22))
        // The day before turning 18: still 17, still a minor.
        XCTAssertEqual(hero.age(on: day(2026, 12, 21), calendar: calendar), 17)
        XCTAssertTrue(hero.isMinor(on: day(2026, 12, 21), calendar: calendar))
        // On the 18th birthday: an adult.
        XCTAssertEqual(hero.age(on: day(2026, 12, 22), calendar: calendar), 18)
        XCTAssertFalse(hero.isMinor(on: day(2026, 12, 22), calendar: calendar))
    }

    func testCleanNameTrimsSpaces() {
        XCTAssertEqual(HeroProfile.cleanName("  Zed \n"), "Zed")
    }

    func testCleanNameRejectsEmptyAndTooLong() {
        XCTAssertNil(HeroProfile.cleanName(""))
        XCTAssertNil(HeroProfile.cleanName("    "))
        let tooLong = String(repeating: "a", count: GameConfig.maxNameLength + 1)
        XCTAssertNil(HeroProfile.cleanName(tooLong))
        let justRight = String(repeating: "a", count: GameConfig.maxNameLength)
        XCTAssertEqual(HeroProfile.cleanName(justRight), justRight)
    }
}
