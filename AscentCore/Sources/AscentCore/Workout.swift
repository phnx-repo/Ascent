import Foundation

/// One set you did: an exercise and how many reps (or seconds).
public struct LoggedSet: Codable, Equatable, Hashable {
    public var exerciseID: String
    public var value: Int

    public init(exerciseID: String, value: Int) {
        self.exerciseID = exerciseID
        self.value = value
    }
}

/// A finished workout, kept in your history.
public struct WorkoutSession: Codable, Identifiable, Equatable {
    public var id: UUID
    public var date: Date
    public var sets: [LoggedSet]
    public var durationSeconds: Int
    /// Work XP actually paid (after the daily cap). Used to apply the cap to later workouts that day.
    public var workXP: Int
    /// All XP this workout gave (finish + work + records; quests are counted separately).
    public var xpEarned: Int
    /// Exercises where this workout beat your old best.
    public var newRecords: [String]
    /// Stat XP this workout gave, keyed by stat name. Taken back if the workout is deleted.
    public var statGain: [String: Int]

    public init(id: UUID = UUID(), date: Date, sets: [LoggedSet], durationSeconds: Int,
                workXP: Int = 0, xpEarned: Int = 0, newRecords: [String] = [],
                statGain: [String: Int] = [:]) {
        self.id = id
        self.date = date
        self.sets = sets
        self.durationSeconds = durationSeconds
        self.workXP = workXP
        self.xpEarned = xpEarned
        self.newRecords = newRecords
        self.statGain = statGain
    }

    /// Total reps or seconds for one exercise in this workout.
    public func total(of exerciseID: String) -> Int {
        sets.filter { $0.exerciseID == exerciseID }.reduce(0) { $0 + $1.value }
    }

    /// Total reps across every rep-based exercise.
    public var totalReps: Int {
        sets.filter { ExerciseCatalog.find($0.exerciseID)?.kind == .reps }.reduce(0) { $0 + $1.value }
    }
}

/// One exercise in a plan: how many sets, and the target per set.
public struct PlannedExercise: Codable, Equatable, Identifiable {
    public var exerciseID: String
    public var sets: Int
    public var target: Int
    public var id: String { exerciseID }

    public init(exerciseID: String, sets: Int, target: Int) {
        self.exerciseID = exerciseID
        self.sets = sets
        self.target = target
    }
}

/// A full workout plan, from the built-in planner or from the Coach.
public struct WorkoutPlan: Codable, Equatable {
    public var title: String
    public var exercises: [PlannedExercise]
    public var note: String?
    public var fromCoach: Bool

    public init(title: String, exercises: [PlannedExercise], note: String? = nil, fromCoach: Bool = false) {
        self.title = title
        self.exercises = exercises
        self.note = note
        self.fromCoach = fromCoach
    }
}

/// A workout you've started but not finished. Saved after every set,
/// so closing the app mid-workout loses nothing.
public struct InProgressWorkout: Codable, Equatable {
    public var startedAt: Date
    public var plan: WorkoutPlan
    public var sets: [LoggedSet]

    public init(startedAt: Date, plan: WorkoutPlan, sets: [LoggedSet] = []) {
        self.startedAt = startedAt
        self.plan = plan
        self.sets = sets
    }
}
