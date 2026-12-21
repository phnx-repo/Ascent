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
}
