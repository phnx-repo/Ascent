import Foundation
import Observation
import AscentCore

/// Holds the player's save while the app runs, and writes changes to the phone.
@Observable
final class AppModel {
    private(set) var save = SaveData()
    /// Set when the save can't be opened. While set, the app never writes,
    /// so it can't overwrite progress it failed to read.
    private(set) var problem: String?

    private let store: SaveStore?

    init() {
        guard let store = try? SaveStore.inApplicationSupport() else {
            self.store = nil
            problem = "The app couldn't find its storage folder."
            return
        }
        self.store = store
        do {
            save = try store.load()
        } catch SaveError.madeByNewerApp(_) {
            problem = "Your save comes from a newer version of Ascent. Install the newest build."
        } catch {
            problem = "Your save couldn't be read. Try closing and reopening the app."
        }
    }

    /// Creates the hero from the first-launch screen. Returns false if the name is not valid.
    @discardableResult
    func createHero(name: String, birthDate: Date) -> Bool {
        guard problem == nil, let store, let cleanName = HeroProfile.cleanName(name) else { return false }
        var updated = save
        updated.hero = HeroProfile(name: cleanName, birthDate: Calendar.current.startOfDay(for: birthDate))
        do {
            try store.save(updated)
            save = updated
            return true
        } catch {
            problem = "Your hero couldn't be saved. Try again after reopening the app."
            return false
        }
    }
}
