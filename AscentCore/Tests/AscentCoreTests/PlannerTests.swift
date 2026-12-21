import XCTest
@testable import AscentCore

final class PlannerTests: XCTestCase {
    private let squat = ExerciseCatalog.find("squat")!

    private func session(_ values: [Int], _ id: String = "squat") -> WorkoutSession {
        WorkoutSession(date: T.monday, sets: values.map { LoggedSet(exerciseID: id, value: $0) }, durationSeconds: 0)
    }

    func testNewExerciseStartsAtBeginnerTarget() {
        XCTAssertEqual(Planner.nextTarget(for: squat, history: [], isMinor: false), squat.startTarget)
    }

    func testAllSetsDoneRaisesTargetSlowly() {
        // Weakest set 15, all 3 sets done: +1 step.
        XCTAssertEqual(Planner.nextTarget(for: squat, history: [session([16, 15, 15])], isMinor: false), 15 + squat.step)
    }

    func testMissedSetsKeepTheTarget() {
        XCTAssertEqual(Planner.nextTarget(for: squat, history: [session([15, 15])], isMinor: false), 15)
    }

    func testUnder18StepsAreSmallerAndCapped() {
        XCTAssertEqual(Planner.nextTarget(for: squat, history: [session([15, 15, 15])], isMinor: true), 16)
        let cap = Planner.cap(for: squat, isMinor: true)
        XCTAssertLessThan(cap, squat.maxTarget)
        XCTAssertEqual(Planner.nextTarget(for: squat, history: [session([100, 100, 100])], isMinor: true), cap)
    }

    func testRotationAndEasierVersions() {
        let first = Planner.nextPlan(history: [], isMinor: false)
        XCTAssertEqual(first.title, "Push & Legs")
        // A beginner gets knee push-ups before full push-ups.
        XCTAssertEqual(first.exercises.first?.exerciseID, "knee_pushup")
        let second = Planner.nextPlan(history: [session([10, 10, 10])], isMinor: false)
        XCTAssertEqual(second.title, "Pull & Cardio")
        XCTAssertEqual(second.exercises.first?.exerciseID, "band_pullup")
    }

    func testEveryPlannedExerciseExists() {
        for n in 0..<3 {
            let plan = Planner.nextPlan(history: Array(repeating: session([10]), count: n), isMinor: false)
            for item in plan.exercises { XCTAssertNotNil(ExerciseCatalog.find(item.exerciseID)) }
        }
    }
}
