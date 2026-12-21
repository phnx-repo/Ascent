import Foundation

public enum SaveError: Error, Equatable {
    /// The save was made by a newer version of the app. We refuse to touch it,
    /// so an older build can never overwrite newer progress.
    case madeByNewerApp(version: Int)
    /// A backup file that isn't an Ascent backup, or is broken.
    case notABackup
}

/// Reads and writes `SaveData` to a file.
public struct SaveStore {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// The normal save file: inside the app's private "Application Support" folder.
    /// This folder survives re-installing the app over itself (same bundle ID).
    public static func inApplicationSupport() throws -> SaveStore {
        let folder = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true)
        return SaveStore(fileURL: folder.appendingPathComponent("save.json"))
    }

    /// Loads the save.
    /// - No file yet: returns an empty save (first launch).
    /// - File can't be understood: moves it aside (never deletes it) and returns an empty save.
    /// - File can't be read at all, or is from a newer app: throws, so nothing gets overwritten.
    public func load() throws -> SaveData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return SaveData() }

        let raw = try Data(contentsOf: fileURL)
        var saved: SaveData
        do {
            saved = try Self.decoder.decode(SaveData.self, from: raw)
        } catch {
            try keepUnreadableFileAside()
            return SaveData()
        }
        guard saved.version <= SaveData.currentVersion else {
            throw SaveError.madeByNewerApp(version: saved.version)
        }
        saved.version = SaveData.currentVersion // older saves are upgraded on load
        return saved
    }

    /// Writes the save. "Atomic" means a half-written file can never replace a good one.
    public func save(_ data: SaveData) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(data).write(to: fileURL, options: .atomic)
    }

    /// Renames a broken save to "save-unreadable-<time>.json" so it can still be rescued.
    private func keepUnreadableFileAside() throws {
        let stamp = Int(Date().timeIntervalSince1970)
        let target = fileURL.deletingLastPathComponent()
            .appendingPathComponent("save-unreadable-\(stamp).json")
        try FileManager.default.moveItem(at: fileURL, to: target)
    }

    // MARK: Backups

    /// Turns a save into backup file data (the same JSON as the save file).
    public static func backupData(_ data: SaveData) throws -> Data {
        try encoder.encode(data)
    }

    /// Reads a backup file. Throws instead of guessing, so a bad file can never
    /// replace your progress.
    public static func readBackup(_ raw: Data) throws -> SaveData {
        guard var saved = try? decoder.decode(SaveData.self, from: raw), saved.hero != nil else {
            throw SaveError.notABackup
        }
        guard saved.version <= SaveData.currentVersion else {
            throw SaveError.madeByNewerApp(version: saved.version)
        }
        saved.version = SaveData.currentVersion
        return saved
    }

    /// Copies the current save next to it as "save-before-<reason>-<time>.json".
    /// Used before an import replaces everything, as an extra safety net.
    public func keepCopy(reason: String) throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let stamp = Int(Date().timeIntervalSince1970)
        let target = fileURL.deletingLastPathComponent()
            .appendingPathComponent("save-before-\(reason)-\(stamp).json")
        try FileManager.default.copyItem(at: fileURL, to: target)
    }

    // Dates are written as readable text (for example 2008-12-22T00:00:00Z).
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
