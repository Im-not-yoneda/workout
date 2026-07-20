import Foundation

struct DurationExerciseInput {
    let sets: Int
    let restSeconds: Int
}

enum WorkoutTimeStatus: Equatable {
    case noLimit
    case onTrack(spareSeconds: Int)
    case overrun(seconds: Int)
}

enum WorkoutRules {
    static let defaultSetExecutionSeconds = 45
    static let defaultTransitionSeconds = 90

    static func estimatedDurationSeconds(for exercises: [DurationExerciseInput]) -> Int {
        guard !exercises.isEmpty else { return 0 }

        let exerciseSeconds = exercises.reduce(0) { result, exercise in
            let sets = max(0, exercise.sets)
            let work = sets * defaultSetExecutionSeconds
            let rests = max(0, sets - 1) * max(0, exercise.restSeconds)
            return result + work + rests
        }
        let transitions = max(0, exercises.count - 1) * defaultTransitionSeconds
        return exerciseSeconds + transitions
    }

    static func status(remainingBudgetSeconds: Int?, estimatedRemainingSeconds: Int) -> WorkoutTimeStatus {
        guard let remainingBudgetSeconds else { return .noLimit }
        let difference = remainingBudgetSeconds - estimatedRemainingSeconds
        return difference >= 0 ? .onTrack(spareSeconds: difference) : .overrun(seconds: -difference)
    }

    static func recommendedWeight(
        previousWeightKg: Double,
        repetitions: Int,
        rir: Int,
        repLower: Int,
        repUpper: Int,
        targetRIR: Int,
        incrementKg: Double
    ) -> Double {
        guard previousWeightKg > 0, incrementKg > 0 else { return max(0, previousWeightKg) }

        if repetitions >= repUpper && rir >= targetRIR {
            return rounded(previousWeightKg + incrementKg, to: incrementKg)
        }

        if repetitions < repLower || (rir == 0 && repetitions < repUpper) {
            return rounded(max(0, previousWeightKg - incrementKg), to: incrementKg)
        }

        return rounded(previousWeightKg, to: incrementKg)
    }

    static func rounded(_ weight: Double, to increment: Double) -> Double {
        guard increment > 0 else { return weight }
        return (weight / increment).rounded() * increment
    }

    static func durationLabel(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let minutes = clamped / 60
        let remainder = clamped % 60
        return String(format: "%d:%02d", minutes, remainder)
    }
}
