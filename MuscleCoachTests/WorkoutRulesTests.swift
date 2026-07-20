import XCTest
@testable import MuscleCoach

final class WorkoutRulesTests: XCTestCase {
    func testDurationIncludesWorkRestAndTransitions() {
        let result = WorkoutRules.estimatedDurationSeconds(for: [
            DurationExerciseInput(sets: 3, restSeconds: 120),
            DurationExerciseInput(sets: 2, restSeconds: 60)
        ])

        XCTAssertEqual(result, 3 * 45 + 2 * 120 + 90 + 2 * 45 + 60)
    }

    func testSuccessfulTopOfRangeIncreasesWeight() {
        let result = WorkoutRules.recommendedWeight(
            previousWeightKg: 80,
            repetitions: 10,
            rir: 2,
            repLower: 6,
            repUpper: 10,
            targetRIR: 2,
            incrementKg: 2.5
        )

        XCTAssertEqual(result, 82.5)
    }

    func testMissedLowerRangeReducesWeight() {
        let result = WorkoutRules.recommendedWeight(
            previousWeightKg: 80,
            repetitions: 5,
            rir: 0,
            repLower: 6,
            repUpper: 10,
            targetRIR: 2,
            incrementKg: 2.5
        )

        XCTAssertEqual(result, 77.5)
    }

    func testMiddleOfRangeMaintainsWeight() {
        let result = WorkoutRules.recommendedWeight(
            previousWeightKg: 80,
            repetitions: 8,
            rir: 2,
            repLower: 6,
            repUpper: 10,
            targetRIR: 2,
            incrementKg: 2.5
        )

        XCTAssertEqual(result, 80)
    }

    func testTimeStatusReportsOverrun() {
        XCTAssertEqual(
            WorkoutRules.status(remainingBudgetSeconds: 600, estimatedRemainingSeconds: 780),
            .overrun(seconds: 180)
        )
    }
}
