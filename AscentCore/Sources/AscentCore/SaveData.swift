import Foundation

/// Everything the app remembers. Saved as one JSON file on the phone,
/// and the backup file uses exactly the same format.
/// Your AI key is NOT in here: it lives in the iPhone Keychain.
public struct SaveData: Codable, Equatable {
    /// Bump this when the save format changes, so old saves can be upgraded.
    /// 1 = Phase 1 (hero only). 2 = full game.
    public static let currentVersion = 2

    public var version: Int
    public var hero: HeroProfile?
    public var workouts: [WorkoutSession]
    public var inProgress: InProgressWorkout?
    /// The next workout. Made by the Coach (if on) or the built-in planner.
    public var nextPlan: WorkoutPlan?
    public var quests: QuestBoard
    public var streak: StreakState
    public var bodyLogs: [BodyLog]
    public var settings: AppSettings
    public var chat: [ChatMessage]
    /// Monday of the week the Coach last reviewed, and its review text.
    public var lastReview: CoachReview?

    public init(hero: HeroProfile? = nil) {
        version = Self.currentVersion
        self.hero = hero
        workouts = []
        inProgress = nil
        nextPlan = nil
        quests = QuestBoard()
        streak = StreakState()
        bodyLogs = []
        settings = AppSettings()
        chat = []
        lastReview = nil
    }

    // Reading an older save: anything missing gets its starting value.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        hero = try c.decodeIfPresent(HeroProfile.self, forKey: .hero)
        workouts = try c.decodeIfPresent([WorkoutSession].self, forKey: .workouts) ?? []
        inProgress = try c.decodeIfPresent(InProgressWorkout.self, forKey: .inProgress)
        nextPlan = try c.decodeIfPresent(WorkoutPlan.self, forKey: .nextPlan)
        quests = try c.decodeIfPresent(QuestBoard.self, forKey: .quests) ?? QuestBoard()
        streak = try c.decodeIfPresent(StreakState.self, forKey: .streak) ?? StreakState()
        bodyLogs = try c.decodeIfPresent([BodyLog].self, forKey: .bodyLogs) ?? []
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        chat = try c.decodeIfPresent([ChatMessage].self, forKey: .chat) ?? []
        lastReview = try c.decodeIfPresent(CoachReview.self, forKey: .lastReview)
    }
}

/// Your choices in Settings.
public struct AppSettings: Codable, Equatable {
    public var weeklyTarget = GameConfig.defaultWeeklyTarget
    public var restSeconds = GameConfig.defaultRestSeconds
    public var sounds = true
    public var haptics = true
    public var units = Units.metric
    /// Daily reminder at this time (hour and minute).
    public var dailyReminder = true
    public var reminderHour = 18
    public var reminderMinute = 0
    /// Extra nudge late in the week when you're behind your target.
    public var behindReminder = true
    /// The Coach (AI). Always treated as off for under-18s.
    public var coachEnabled = true
    /// Gemini model name. Changeable in case Google renames its free model.
    public var coachModel = GameConfig.defaultCoachModel

    public init() {}

    // Each field falls back to its default, so new settings never break old saves.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        weeklyTarget = try c.decodeIfPresent(Int.self, forKey: .weeklyTarget) ?? d.weeklyTarget
        restSeconds = try c.decodeIfPresent(Int.self, forKey: .restSeconds) ?? d.restSeconds
        sounds = try c.decodeIfPresent(Bool.self, forKey: .sounds) ?? d.sounds
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? d.haptics
        units = try c.decodeIfPresent(Units.self, forKey: .units) ?? d.units
        dailyReminder = try c.decodeIfPresent(Bool.self, forKey: .dailyReminder) ?? d.dailyReminder
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? d.reminderHour
        reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? d.reminderMinute
        behindReminder = try c.decodeIfPresent(Bool.self, forKey: .behindReminder) ?? d.behindReminder
        coachEnabled = try c.decodeIfPresent(Bool.self, forKey: .coachEnabled) ?? d.coachEnabled
        coachModel = try c.decodeIfPresent(String.self, forKey: .coachModel) ?? d.coachModel
    }
}

/// One line in the Coach chat.
public struct ChatMessage: Codable, Identifiable, Equatable {
    public enum Role: String, Codable { case me, coach }
    public var id: UUID
    public var role: Role
    public var text: String
    public var date: Date

    public init(id: UUID = UUID(), role: Role, text: String, date: Date) {
        self.id = id
        self.role = role
        self.text = text
        self.date = date
    }
}

/// The Coach's weekly review.
public struct CoachReview: Codable, Equatable {
    public var weekKey: String
    public var text: String

    public init(weekKey: String, text: String) {
        self.weekKey = weekKey
        self.text = text
    }
}
