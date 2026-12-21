import XCTest
@testable import AscentCore

final class RewardsTests: XCTestCase {
    func testIDsAreUnique() {
        XCTAssertEqual(Set(Rewards.all.map(\.id)).count, Rewards.all.count)
    }

    func testDefaultsAreAlwaysUnlocked() {
        let fresh = Milestones()
        XCTAssertTrue(Rewards.find(Rewards.defaultTitleID)!.unlocked(fresh))
        XCTAssertTrue(Rewards.find(Rewards.defaultThemeID)!.unlocked(fresh))
    }

    func testNewlyUnlocked() {
        var before = Milestones()
        before.level = 4
        var after = before
        after.level = 5
        XCTAssertEqual(Rewards.newlyUnlocked(before: before, after: after).map(\.id), ["gear-bolt"])
    }
}
