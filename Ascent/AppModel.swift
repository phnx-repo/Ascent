import Foundation
import Observation
import AscentCore

/// The app's memory while it runs. Screens read `save` and call the methods below.
/// Every change is saved to the phone straight away.
@MainActor
@Observable
final class AppModel {
    private(set) var save = SaveData()
    /// Set when the save can't be read safely. The app then shows a warning and never saves.
    private(set) var loadProblem: String?
    private let store: SaveStore?
    let calendar = GameCalendar.make()

    // Things screens show once, then clear.
    var workoutResult: WorkoutResultBox?
    var banner: String?
    var coachBusy = false
    var coachError: String?

    init() {
        // `store` is set exactly once. If loading fails, `loadProblem` stops all saving,
        // so a save we couldn't read is never overwritten.
        store = try? SaveStore.inApplicationSupport()
        if let store {
            do {
                save = try store.load()
            } catch SaveError.madeByNewerApp(_) {
                loadProblem = "This save was made by a newer version of Ascent. Install the newest build. Your data is safe and untouched."
            } catch {
                loadProblem = "Couldn't open the save file: \(error.localizedDescription)"
            }
        } else {
            loadProblem = "Couldn't find the app's storage folder."
        }
        refresh()
    }

    /// Changes the save, then writes it to the phone and updates reminders.
    func update(_ change: (inout SaveData) -> Void) {
        change(&save)
        persist()
    }

    private func persist() {
        guard loadProblem == nil, let store else { return }
        try? store.save(save)
        Reminders.reschedule(for: save, calendar: calendar)
    }

    // MARK: Game actions

    /// Called on launch and whenever the app comes back to the screen.
    func refresh() {
        guard save.hero != nil else { return }
        var report = StreakReport()
        update { report = $0.refresh(now: .now, calendar: calendar) }
        if report.shieldsUsed > 0 {
            banner = "A shield saved your streak. 🛡️"
        } else if report.streakLost {
            banner = "New week, fresh start. Your streak begins again."
        } else if report.hitWeeks > 0 {
            banner = "Weekly target hit! Streak: \(save.streak.weeks) weeks."
        }
        if report.shieldsEarned > 0 { banner = (banner ?? "") + " You earned a shield." }
    }

    func createHero(name: String, birthDate: Date) {
        update { _ = $0.createHero(name: name, birthDate: birthDate, now: .now, calendar: calendar) }
    }

    func finishWorkout() {
        var result: WorkoutResult?
        update { result = $0.finishWorkout(now: .now, calendar: calendar) }
        if let result {
            workoutResult = WorkoutResultBox(result: result)
            Feedback.play(result.leveledUp ? .levelUp : .questClaimed, sounds: save.settings.sounds, haptics: save.settings.haptics)
        }
    }

    func claim(_ quest: Quest) {
        var claim: QuestClaim?
        update { claim = $0.claimQuest(quest.id, now: .now, calendar: calendar) }
        guard let claim else { return }
        Feedback.play(claim.levelAfter > claim.levelBefore ? .levelUp : .questClaimed,
                      sounds: save.settings.sounds, haptics: save.settings.haptics)
        var text = "+\(claim.xp) XP"
        if claim.levelAfter > claim.levelBefore { text += " · Level \(claim.levelAfter)!" }
        let unlocked = claim.unlocked.compactMap { Rewards.find($0)?.name }
        if !unlocked.isEmpty { text += " · Unlocked: " + unlocked.joined(separator: ", ") }
        banner = text
    }

    func progress(_ quest: Quest) -> Int {
        save.progress(of: quest, now: .now, calendar: calendar)
    }

    var isMinor: Bool { save.isMinor(now: .now, calendar: calendar) }
    var heroClass: HeroClass { Progression.heroClass(workouts: save.workouts, now: .now, calendar: calendar) }
    var bestSets: [String: Int] { Progression.bestSets(in: save.workouts) }

    // MARK: Backups

    /// Writes a backup file to a temporary folder and returns where it is, for the Share sheet.
    func makeBackupFile() -> URL? {
        guard let data = try? SaveStore.backupData(save) else { return nil }
        let stamp = GameCalendar.dayKey(.now, calendar)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Ascent-backup-\(stamp).json")
        do { try data.write(to: url, options: .atomic) } catch { return nil }
        return url
    }

    /// Checks a backup file. Returns it if it's good, or an error message.
    func readBackup(at url: URL) -> Result<SaveData, BackupProblem> {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let raw = try? Data(contentsOf: url) else { return .failure(BackupProblem(message: "Couldn't read that file.")) }
        do {
            return .success(try SaveStore.readBackup(raw))
        } catch SaveError.madeByNewerApp(_) {
            return .failure(BackupProblem(message: "That backup is from a newer version of Ascent. Install the newest build first."))
        } catch {
            return .failure(BackupProblem(message: "That file isn't an Ascent backup."))
        }
    }

    /// Replaces everything with a backup. Keeps a copy of the old save first, just in case.
    func restore(_ backup: SaveData) {
        try? store?.keepCopy(reason: "import")
        update { $0 = backup }
        refresh()
        banner = "Backup restored."
    }

    // MARK: Coach (AI)

    var hasCoachKey: Bool { Keychain.readKey() != nil }
    var coachReady: Bool { save.coachAllowed(now: .now, calendar: calendar) && hasCoachKey }

    private var client: GeminiClient? {
        guard coachReady, let key = Keychain.readKey() else { return nil }
        return GeminiClient(apiKey: key, model: save.settings.coachModel)
    }

    private var facts: String { CoachContext.summary(save, now: .now, calendar: calendar) }

    /// Runs one Coach request with a busy flag and a friendly error if it fails.
    private func runCoach(_ work: (GeminiClient) async throws -> Void) async {
        guard let client else { return }
        coachBusy = true
        coachError = nil
        defer { coachBusy = false }
        do { try await work(client) } catch {
            coachError = (error as? LocalizedError)?.errorDescription ?? "The Coach couldn't answer. Built-in plans still work."
        }
    }

    func sendChat(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        update { $0.addChat(ChatMessage(role: .me, text: String(trimmed.prefix(500)), date: .now)) }
        // Safety first: pain or injury always gets the same careful answer, without asking the AI.
        if CoachSafety.mentionsPain(trimmed) {
            update { $0.addChat(ChatMessage(role: .coach, text: CoachSafety.painReply, date: .now)) }
            return
        }
        let history = save.chat.suffix(GameConfig.chatLinesSentToCoach)
            .map { "\($0.role == .me ? "User" : "Coach"): \($0.text)" }
            .joined(separator: "\n")
        let prompt = """
        Facts about the user (JSON): \(facts)
        Recent chat:
        \(history)
        Reply to the user's last message in 1-4 short sentences.
        Answer as JSON: {"reply": "..."}
        """
        await runCoach { client in
            let raw = try await client.ask(system: CoachSafety.systemRules, prompt: prompt)
            guard let reply = CoachParser.reply(from: raw) else { throw GeminiClient.Failure.other("The Coach gave an empty answer.") }
            update { $0.addChat(ChatMessage(role: .coach, text: reply, date: .now)) }
        }
    }

    func coachPlan() async {
        let prompt = """
        Facts about the user (JSON): \(facts)
        Exercises you may use (JSON): \(CoachContext.exerciseList(save, isMinor: isMinor))
        Plan the user's next home workout: 4-6 exercises, balanced with what they did recently. \
        Targets are per set: reps, or seconds for holds and cardio. Increase slowly.
        Answer as JSON: {"title": "...", "note": "one short tip", "exercises": [{"id": "...", "sets": 3, "target": 10}]}
        """
        await runCoach { client in
            let raw = try await client.ask(system: CoachSafety.systemRules, prompt: prompt)
            guard let plan = CoachParser.plan(from: raw, history: save.workouts, isMinor: isMinor) else {
                throw GeminiClient.Failure.other("The Coach's plan didn't make sense, so the built-in plan stays.")
            }
            update { $0.nextPlan = plan }
            banner = "New plan from Coach: \(plan.title)"
        }
    }

    func coachQuests() async {
        let dayKey = GameCalendar.dayKey(.now, calendar)
        let prompt = """
        Facts about the user (JSON): \(facts)
        Exercises you may use (JSON): \(CoachContext.exerciseList(save, isMinor: isMinor))
        Make 2 small daily quests for today that fit the user. "type" is "reps" or "seconds" and must match the exercise.
        Answer as JSON: {"quests": [{"type": "reps", "exercise": "squat", "target": 40}]}
        """
        await runCoach { client in
            let raw = try await client.ask(system: CoachSafety.systemRules, prompt: prompt)
            let quests = CoachParser.dailyQuests(from: raw, dayKey: dayKey, best: bestSets, isMinor: isMinor)
            guard !quests.isEmpty else { throw GeminiClient.Failure.other("The Coach's quests didn't make sense, so today's quests stay.") }
            update { $0.useCoachDailyQuests(quests) }
            banner = "Coach made new daily quests."
        }
    }

    func coachReview() async {
        let weekKey = GameCalendar.weekKey(.now, calendar)
        let prompt = """
        Facts about the user (JSON): \(facts)
        Write a short, warm review of the user's week so far: what went well, and one thing to try next. \
        Max 5 sentences.
        Answer as JSON: {"reply": "..."}
        """
        await runCoach { client in
            let raw = try await client.ask(system: CoachSafety.systemRules, prompt: prompt)
            guard let text = CoachParser.reply(from: raw) else { throw GeminiClient.Failure.other("The Coach gave an empty answer.") }
            update { $0.lastReview = CoachReview(weekKey: weekKey, text: text) }
        }
    }

    // MARK: Debug menu (only in special builds, see Settings)

    #if DEBUG_MENU
    func debugAddXP(_ xp: Int) { update { $0.hero?.totalXP += xp } }
    func debugReset() { update { $0 = SaveData() } }
    #endif
}

/// Why a backup file couldn't be used, in plain words.
struct BackupProblem: Error {
    let message: String
}

/// Wraps a workout result so a sheet can show it.
struct WorkoutResultBox: Identifiable {
    let id = UUID()
    let result: WorkoutResult
}
