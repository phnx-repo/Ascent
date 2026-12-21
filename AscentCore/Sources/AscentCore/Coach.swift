import Foundation

/// Safety rules for the Coach. These run on the phone, so they work
/// no matter what the AI says.
public enum CoachSafety {
    /// Words that mean pain or injury. If your message has one, the app answers
    /// with `painReply` itself and does not ask the AI for a workout.
    static let painWords: Set<String> = [
        "pain", "painful", "hurt", "hurts", "hurting", "injury", "injured", "injure",
        "sprain", "sprained", "strain", "strained", "dizzy", "faint", "fainted", "numb",
        "swollen", "swelling", "bleeding", "broken", "fracture", "torn", "ache", "aches",
        "aching", "twinge", "pulled", "tingling",
    ]

    public static func mentionsPain(_ text: String) -> Bool {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        return words.contains { painWords.contains($0) }
    }

    public static let painReply = """
    That sounds like pain or an injury, so let's play it safe. Please stop training that area and rest. \
    If it's sharp, swollen, getting worse, or not better in a few days, see a doctor or physio. \
    I can't give medical advice, and you should never train through pain. Your quests will wait, \
    and rest days never break your streak.
    """

    /// The Coach's standing rules, sent with every request.
    public static let systemRules = """
    You are "Coach" inside Ascent, a personal workout game. The user trains at home with bodyweight, \
    a pull-up bar, resistance bands, a mat and a jump rope. Personality: warm, encouraging, short and clear. \
    Celebrate small wins. Use plain words.
    Rules you must always follow:
    - Never give medical advice, diagnoses or treatment ideas.
    - If the user mentions pain, injury, dizziness or feeling unwell: tell them to stop, rest, and see a \
    doctor or physio. Never suggest training through pain.
    - Increase difficulty slowly. Never suggest maximal or "to failure" efforts.
    - No diet plans, calorie targets or supplements.
    - Only use exercises from the list you are given.
    - Always answer with JSON in exactly the format asked for.
    """
}

/// Builds the facts the Coach sees. Only workout data, age and game stats.
/// Never your name, birthday or anything else.
public enum CoachContext {
    public static func summary(_ save: SaveData, now: Date, calendar: Calendar) -> String {
        guard let hero = save.hero else { return "{}" }
        let week = GameCalendar.weekInterval(now, calendar)
        let recent = save.workouts.suffix(8).map { workout -> [String: Any] in
            var totals: [String: Int] = [:]
            for set in workout.sets { totals[set.exerciseID, default: 0] += set.value }
            return ["day": GameCalendar.dayKey(workout.date, calendar), "totals": totals]
        }
        let facts: [String: Any] = [
            "age": hero.age(on: now, calendar: calendar),
            "level": hero.level,
            "stats": Dictionary(uniqueKeysWithValues: Stat.allCases.map { ($0.rawValue, hero.statValue($0)) }),
            "class": Progression.heroClass(workouts: save.workouts, now: now, calendar: calendar).name,
            "weeklyTargetDays": save.settings.weeklyTarget,
            "daysTrainedThisWeek": GameCalendar.trainingDays(save.workouts, in: week, calendar),
            "streakWeeks": save.streak.weeks,
            "totalWorkouts": save.workouts.count,
            "bestSingleSet": Progression.bestSets(in: save.workouts),
            "recentWorkouts": Array(recent),
        ]
        return json(facts)
    }

    /// The exercise list with the app's safe limits, so the Coach can plan inside them.
    public static func exerciseList(_ save: SaveData, isMinor: Bool) -> String {
        let list = ExerciseCatalog.all.map { exercise -> [String: Any] in
            ["id": exercise.id, "name": exercise.name, "unit": exercise.kind.rawValue,
             "suggestedTarget": Planner.nextTarget(for: exercise, history: save.workouts, isMinor: isMinor),
             "maxTarget": Planner.cap(for: exercise, isMinor: isMinor)]
        }
        return json(list)
    }

    static func json(_ value: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }
}

/// Checks the Coach's answers. Anything odd is fixed or thrown away,
/// so a bad AI answer can never break your save or hand out silly XP.
public enum CoachParser {
    // The JSON shapes the Coach is asked for.
    struct PlanJSON: Decodable {
        struct Item: Decodable { let id: String; let sets: Int; let target: Int }
        let title: String?
        let note: String?
        let exercises: [Item]
    }

    struct QuestsJSON: Decodable {
        struct Item: Decodable { let type: String; let exercise: String?; let target: Int }
        let quests: [Item]
    }

    struct ReplyJSON: Decodable { let reply: String }

    /// A workout plan, with every number pulled back inside safe limits.
    public static func plan(from text: String, history: [WorkoutSession], isMinor: Bool) -> WorkoutPlan? {
        guard let raw: PlanJSON = decode(text) else { return nil }
        let best = Progression.bestSets(in: history)
        var seen = Set<String>()
        var items: [PlannedExercise] = []
        for item in raw.exercises {
            guard let exercise = ExerciseCatalog.find(item.id), !seen.contains(item.id) else { continue }
            seen.insert(item.id)
            let suggested = Planner.nextTarget(for: exercise, history: history, isMinor: isMinor)
            let raise = Int((Double(best[exercise.id] ?? 0) * GameConfig.coachMaxRaise).rounded())
            let highest = min(Planner.cap(for: exercise, isMinor: isMinor), max(suggested, raise))
            items.append(PlannedExercise(exerciseID: exercise.id,
                                         sets: min(max(item.sets, 1), GameConfig.coachMaxSets),
                                         target: min(max(item.target, 1), highest)))
            if items.count == GameConfig.coachMaxExercises { break }
        }
        guard !items.isEmpty else { return nil }
        let title = clip(raw.title, 40) ?? "Coach's Plan"
        return WorkoutPlan(title: title, exercises: items, note: clip(raw.note, 300), fromCoach: true)
    }

    /// Up to 2 daily quests. The app sets the XP and the wording, not the AI.
    public static func dailyQuests(from text: String, dayKey: String, best: [String: Int], isMinor: Bool) -> [Quest] {
        guard let raw: QuestsJSON = decode(text) else { return [] }
        var quests: [Quest] = []
        for item in raw.quests {
            guard let exercise = item.exercise.flatMap(ExerciseCatalog.find) else { continue }
            let goal: QuestGoal
            switch (item.type, exercise.kind) {
            case ("reps", .reps): goal = .reps(exercise: exercise.id)
            case ("seconds", .seconds): goal = .seconds(exercise: exercise.id)
            default: continue
            }
            let highest = 2 * Planner.cap(for: exercise, isMinor: isMinor)
            let target = min(max(item.target, 1), highest)
            quests.append(Quest(id: "c-\(dayKey)-\(quests.count)", title: Quests.describe(goal, target: target),
                                goal: goal, target: target, xp: GameConfig.dailyQuestXP,
                                scope: .daily, fromCoach: true))
            if quests.count == 2 { break }
        }
        return quests
    }

    /// A chat reply or weekly review. Falls back to the raw text if it isn't JSON.
    public static func reply(from text: String) -> String? {
        let answer = (decode(text) as ReplyJSON?)?.reply ?? stripFences(text)
        return clip(answer, 2000)
    }

    // MARK: Helpers

    static func decode<T: Decodable>(_ text: String) -> T? {
        guard let data = stripFences(text).data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Removes ```json fences some AI answers wrap around JSON.
    static func stripFences(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("```") {
            t = String(t.drop(while: { $0 != "\n" })).trimmingCharacters(in: .whitespacesAndNewlines)
            if t.hasSuffix("```") { t = String(t.dropLast(3)) }
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clip(_ text: String?, _ max: Int) -> String? {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return String(t.prefix(max))
    }
}
