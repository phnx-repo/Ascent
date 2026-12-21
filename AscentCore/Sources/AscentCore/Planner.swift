import Foundation

/// The built-in workout planner. Used when the Coach is off, offline, or for under-18s.
/// It rotates through three home workouts and raises targets slowly.
public enum Planner {
    /// The three workouts it rotates through. Each line: first choice, then an easier
    /// version used until you're ready (see `pick`).
    static let days: [(title: String, slots: [[String]])] = [
        ("Push & Legs", [["pushup", "knee_pushup"], ["squat"], ["glute_bridge"], ["plank"], ["jump_rope"]]),
        ("Pull & Cardio", [["pullup", "band_pullup"], ["band_row"], ["lunge"], ["side_plank"], ["mountain_climber"], ["deep_squat_hold"]]),
        ("Full Body", [["pike_pushup"], ["burpee"], ["hollow_hold"], ["band_pull_apart"], ["dead_hang"], ["hip_opener"]]),
    ]

    /// Highest per-set target an exercise ever gets. Under 18 it stops lower.
    public static func cap(for exercise: Exercise, isMinor: Bool) -> Int {
        guard isMinor else { return exercise.maxTarget }
        return max(exercise.startTarget, Int(Double(exercise.maxTarget) * GameConfig.minorTargetCapShare))
    }

    /// How much a target goes up after a good session. Half as much under 18 (at least 1).
    public static func step(for exercise: Exercise, isMinor: Bool) -> Int {
        isMinor ? max(1, exercise.step / 2) : exercise.step
    }

    /// Per-set target for the next session of an exercise.
    /// - Never done: the beginner start target.
    /// - Last time you did all sets: your weakest set + one step.
    /// - Last time you did fewer sets: your weakest set again (no increase).
    public static func nextTarget(for exercise: Exercise, history: [WorkoutSession], isMinor: Bool) -> Int {
        let cap = cap(for: exercise, isMinor: isMinor)
        guard let last = history.sorted(by: { $0.date > $1.date })
            .first(where: { $0.sets.contains { $0.exerciseID == exercise.id } }) else {
            return min(exercise.startTarget, cap)
        }
        let values = last.sets.filter { $0.exerciseID == exercise.id }.map(\.value)
        let weakest = values.min() ?? exercise.startTarget
        let didAllSets = values.count >= GameConfig.setsPerExercise
        let next = didAllSets ? weakest + step(for: exercise, isMinor: isMinor) : weakest
        return min(max(1, next), cap)
    }

    /// The next workout from the rotation.
    public static func nextPlan(history: [WorkoutSession], isMinor: Bool) -> WorkoutPlan {
        let day = days[history.count % days.count]
        let best = Progression.bestSets(in: history)
        let exercises = day.slots.compactMap { pick($0, best: best) }.map { exercise in
            PlannedExercise(exerciseID: exercise.id, sets: GameConfig.setsPerExercise,
                            target: nextTarget(for: exercise, history: history, isMinor: isMinor))
        }
        let note = isMinor ? "Go steady and keep good form. Stop if anything hurts." : nil
        return WorkoutPlan(title: day.title, exercises: exercises, note: note)
    }

    /// Picks the first choice once you're ready for it, otherwise the easier version.
    /// "Ready" = you've done the first choice before, or you've maxed out the easier one
    /// (at least 15 knee push-ups or band pull-ups in one set).
    static func pick(_ choices: [String], best: [String: Int]) -> Exercise? {
        let found = choices.compactMap(ExerciseCatalog.find)
        guard let first = found.first else { return nil }
        guard found.count > 1 else { return first }
        let easier = found[1]
        if best[first.id] != nil || (best[easier.id] ?? 0) >= 15 { return first }
        return easier
    }
}
