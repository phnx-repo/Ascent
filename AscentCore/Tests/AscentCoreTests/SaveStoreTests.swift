import XCTest
@testable import AscentCore

final class SaveStoreTests: XCTestCase {
    private var folder: URL!
    private var store: SaveStore!

    // Each test gets its own empty temporary folder.
    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store = SaveStore(fileURL: folder.appendingPathComponent("save.json"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testFirstLaunchGivesEmptySave() throws {
        XCTAssertEqual(try store.load(), SaveData())
    }

    func testSaveThenLoadGivesTheSameHero() throws {
        // A whole-second date, because the file stores dates to the second.
        let hero = HeroProfile(name: "Zed", birthDate: Date(timeIntervalSince1970: 1_200_000_000))
        try store.save(SaveData(hero: hero))
        XCTAssertEqual(try store.load().hero, hero)
    }

    func testBrokenFileIsMovedAsideNotDeleted() throws {
        try Data("this is not json".utf8).write(to: store.fileURL)

        XCTAssertEqual(try store.load(), SaveData())

        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertFalse(files.contains("save.json"))
        XCTAssertTrue(files.contains { $0.hasPrefix("save-unreadable-") })
    }

    func testSaveFromNewerAppIsRefused() throws {
        let future = #"{"version": 999}"#
        try Data(future.utf8).write(to: store.fileURL)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? SaveError, .madeByNewerApp(version: 999))
        }
        // The file must still be there, untouched.
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.fileURL.path))
    }

    func testPhaseOneSaveUpgradesWithoutLosingTheHero() throws {
        // Exactly what build 2 (Phase 1) wrote.
        let old = #"{"hero":{"birthDate":"2000-01-01T00:00:00Z","name":"Zed"},"version":1}"#
        try Data(old.utf8).write(to: store.fileURL)

        let loaded = try store.load()
        XCTAssertEqual(loaded.hero?.name, "Zed")
        XCTAssertEqual(loaded.hero?.totalXP, 0)
        XCTAssertEqual(loaded.workouts, [])
        XCTAssertEqual(loaded.settings, AppSettings())
    }

    func testBackupRoundTrip() throws {
        var data = SaveData(hero: HeroProfile(name: "Zed", birthDate: Date(timeIntervalSince1970: 1_200_000_000)))
        data.workouts = [WorkoutSession(date: Date(timeIntervalSince1970: 1_800_000_000),
                                        sets: [LoggedSet(exerciseID: "squat", value: 12)], durationSeconds: 600)]
        let file = try SaveStore.backupData(data)
        XCTAssertEqual(try SaveStore.readBackup(file), data)
    }

    func testBackupRejectsJunkAndEmptySaves() {
        XCTAssertThrowsError(try SaveStore.readBackup(Data("hello".utf8)))
        // A valid file with no hero would wipe your progress, so it is refused too.
        XCTAssertThrowsError(try SaveStore.readBackup(Data(#"{"version":2}"#.utf8)))
    }

    func testKeepCopyLeavesTheOriginal() throws {
        try store.save(SaveData(hero: HeroProfile(name: "Zed", birthDate: Date(timeIntervalSince1970: 0))))
        try store.keepCopy(reason: "import")
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(files.contains("save.json"))
        XCTAssertTrue(files.contains { $0.hasPrefix("save-before-import-") })
    }
}
