import Foundation

/// The hero's four stats. Discipline only grows from showing up, never from one exercise.
public enum Stat: String, Codable, CaseIterable {
    case strength, endurance, agility, discipline

    public var name: String { rawValue.capitalized }
    public var short: String {
        switch self {
        case .strength: return "STR"
        case .endurance: return "END"
        case .agility: return "AGI"
        case .discipline: return "DIS"
        }
    }
}

/// How an exercise is counted: reps, or seconds (holds and timed cardio).
public enum ExerciseKind: String, Codable {
    case reps, seconds

    /// Short unit label, for example "12 reps" or "30 s".
    public func format(_ value: Int) -> String {
        self == .reps ? "\(value) reps" : "\(value) s"
    }
}

/// Body area an exercise trains. Used for workout plans and for your class.
public enum MuscleGroup: String, Codable, CaseIterable {
    case push, pull, legs, core, cardio, mobility
}

public struct Exercise: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let kind: ExerciseKind
    public let group: MuscleGroup
    /// Which stats this exercise raises, and how much of the XP each gets (adds up to 1).
    public let stats: [Stat: Double]
    /// Beginner's first target per set, how much it goes up, and the most it ever asks for.
    public let startTarget: Int
    public let step: Int
    public let maxTarget: Int
}

/// Every exercise the app knows. All work at home with: nothing, a pull-up bar,
/// resistance bands, a mat and a jump rope.
public enum ExerciseCatalog {
    public static let all: [Exercise] = [
        // Push
        Exercise(id: "pushup", name: "Push-ups", kind: .reps, group: .push,
                 stats: [.strength: 1], startTarget: 8, step: 1, maxTarget: 50),
        Exercise(id: "knee_pushup", name: "Knee push-ups", kind: .reps, group: .push,
                 stats: [.strength: 1], startTarget: 10, step: 2, maxTarget: 40),
        Exercise(id: "pike_pushup", name: "Pike push-ups", kind: .reps, group: .push,
                 stats: [.strength: 1], startTarget: 5, step: 1, maxTarget: 30),
        // Legs
        Exercise(id: "squat", name: "Squats", kind: .reps, group: .legs,
                 stats: [.strength: 0.6, .endurance: 0.4], startTarget: 15, step: 2, maxTarget: 60),
        Exercise(id: "lunge", name: "Lunges (each leg)", kind: .reps, group: .legs,
                 stats: [.strength: 0.6, .agility: 0.4], startTarget: 8, step: 1, maxTarget: 30),
        Exercise(id: "glute_bridge", name: "Glute bridges", kind: .reps, group: .legs,
                 stats: [.strength: 1], startTarget: 12, step: 2, maxTarget: 40),
        // Pull
        Exercise(id: "pullup", name: "Pull-ups", kind: .reps, group: .pull,
                 stats: [.strength: 1], startTarget: 2, step: 1, maxTarget: 25),
        Exercise(id: "band_pullup", name: "Band-assisted pull-ups", kind: .reps, group: .pull,
                 stats: [.strength: 1], startTarget: 5, step: 1, maxTarget: 20),
        Exercise(id: "dead_hang", name: "Dead hang", kind: .seconds, group: .pull,
                 stats: [.strength: 0.5, .endurance: 0.5], startTarget: 20, step: 5, maxTarget: 90),
        Exercise(id: "band_row", name: "Band rows", kind: .reps, group: .pull,
                 stats: [.strength: 1], startTarget: 12, step: 2, maxTarget: 40),
        Exercise(id: "band_pull_apart", name: "Band pull-aparts", kind: .reps, group: .pull,
                 stats: [.strength: 0.5, .agility: 0.5], startTarget: 15, step: 2, maxTarget: 40),
        // Core
        Exercise(id: "plank", name: "Plank", kind: .seconds, group: .core,
                 stats: [.endurance: 1], startTarget: 30, step: 5, maxTarget: 180),
        Exercise(id: "side_plank", name: "Side plank (each side)", kind: .seconds, group: .core,
                 stats: [.endurance: 0.5, .agility: 0.5], startTarget: 20, step: 5, maxTarget: 90),
        Exercise(id: "hollow_hold", name: "Hollow hold", kind: .seconds, group: .core,
                 stats: [.endurance: 1], startTarget: 15, step: 5, maxTarget: 60),
        Exercise(id: "knee_raise", name: "Hanging knee raises", kind: .reps, group: .core,
                 stats: [.strength: 0.5, .agility: 0.5], startTarget: 6, step: 1, maxTarget: 25),
        // Cardio
        Exercise(id: "jump_rope", name: "Jump rope", kind: .seconds, group: .cardio,
                 stats: [.endurance: 0.6, .agility: 0.4], startTarget: 60, step: 15, maxTarget: 600),
        Exercise(id: "mountain_climber", name: "Mountain climbers", kind: .seconds, group: .cardio,
                 stats: [.endurance: 0.5, .agility: 0.5], startTarget: 30, step: 5, maxTarget: 120),
        Exercise(id: "burpee", name: "Burpees", kind: .reps, group: .cardio,
                 stats: [.endurance: 1], startTarget: 6, step: 1, maxTarget: 30),
        Exercise(id: "jumping_jack", name: "Jumping jacks", kind: .seconds, group: .cardio,
                 stats: [.endurance: 0.5, .agility: 0.5], startTarget: 45, step: 10, maxTarget: 180),
        // Mobility
        Exercise(id: "hip_opener", name: "Hip openers (each side)", kind: .reps, group: .mobility,
                 stats: [.agility: 1], startTarget: 6, step: 1, maxTarget: 15),
        Exercise(id: "deep_squat_hold", name: "Deep squat hold", kind: .seconds, group: .mobility,
                 stats: [.agility: 1], startTarget: 30, step: 10, maxTarget: 120),
    ]

    private static let byID: [String: Exercise] =
        Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func find(_ id: String) -> Exercise? { byID[id] }

    /// Display name, or the raw id if the exercise was removed in a later version.
    public static func name(_ id: String) -> String { byID[id]?.name ?? id }
}
