import Foundation
import SwiftData

enum ExerciseCategory: String, Codable, CaseIterable, Identifiable {
    case compound
    case isolation

    var id: String { rawValue }
    var label: String { self == .compound ? "コンパウンド" : "アイソレーション" }
}

enum ExercisePriority: String, Codable, CaseIterable, Identifiable {
    case must
    case should
    case optional

    var id: String { rawValue }

    var label: String {
        switch self {
        case .must: "必須"
        case .should: "優先"
        case .optional: "追加"
        }
    }
}

enum WorkoutStatus: String, Codable {
    case active
    case completed
    case abandoned
}

enum SetKind: String, Codable {
    case work
    case drop
    case failureAttempt
}

@Model
final class AppSettings {
    @Attribute(.unique) var id: UUID
    var defaultAvailableMinutes: Int
    var weightUnit: String
    var createdAt: Date

    init(defaultAvailableMinutes: Int = 60, weightUnit: String = "kg") {
        self.id = UUID()
        self.defaultAvailableMinutes = defaultAvailableMinutes
        self.weightUnit = weightUnit
        self.createdAt = .now
    }
}

@Model
final class Equipment {
    @Attribute(.unique) var id: UUID
    var name: String
    var category: String
    var minimumIncrementKg: Double
    var selectableWeightsCSV: String
    var isAvailable: Bool
    var notes: String
    var createdAt: Date

    init(
        name: String,
        category: String = "その他",
        minimumIncrementKg: Double = 2.5,
        selectableWeightsCSV: String = "",
        isAvailable: Bool = true,
        notes: String = ""
    ) {
        self.id = UUID()
        self.name = name
        self.category = category
        self.minimumIncrementKg = minimumIncrementKg
        self.selectableWeightsCSV = selectableWeightsCSV
        self.isAvailable = isAvailable
        self.notes = notes
        self.createdAt = .now
    }

    var selectableWeights: [Double] {
        selectableWeightsCSV
            .split(separator: ",")
            .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            .sorted()
    }
}

@Model
final class Exercise {
    @Attribute(.unique) var id: UUID
    var name: String
    var primaryMusclesText: String
    var secondaryMusclesText: String
    var categoryRaw: String
    var recommendedRepLower: Int
    var recommendedRepUpper: Int
    var defaultRestSeconds: Int
    var minimumIncrementKgOverride: Double?
    var isArchived: Bool
    var equipment: Equipment?
    var createdAt: Date

    init(
        name: String,
        primaryMusclesText: String,
        secondaryMusclesText: String = "",
        category: ExerciseCategory,
        recommendedRepLower: Int,
        recommendedRepUpper: Int,
        defaultRestSeconds: Int,
        equipment: Equipment? = nil,
        minimumIncrementKgOverride: Double? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.primaryMusclesText = primaryMusclesText
        self.secondaryMusclesText = secondaryMusclesText
        self.categoryRaw = category.rawValue
        self.recommendedRepLower = recommendedRepLower
        self.recommendedRepUpper = recommendedRepUpper
        self.defaultRestSeconds = defaultRestSeconds
        self.equipment = equipment
        self.minimumIncrementKgOverride = minimumIncrementKgOverride
        self.isArchived = false
        self.createdAt = .now
    }

    var category: ExerciseCategory {
        get { ExerciseCategory(rawValue: categoryRaw) ?? .compound }
        set { categoryRaw = newValue.rawValue }
    }

    var effectiveIncrementKg: Double {
        minimumIncrementKgOverride ?? equipment?.minimumIncrementKg ?? 2.5
    }
}

@Model
final class WorkoutTemplate {
    @Attribute(.unique) var id: UUID
    var name: String
    var targetMusclesText: String
    var tagsText: String
    var sortOrder: Int
    var isActive: Bool
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \TemplateExercise.template)
    var entries: [TemplateExercise]

    init(
        name: String,
        targetMusclesText: String = "",
        tagsText: String = "",
        sortOrder: Int = 0,
        isActive: Bool = true
    ) {
        self.id = UUID()
        self.name = name
        self.targetMusclesText = targetMusclesText
        self.tagsText = tagsText
        self.sortOrder = sortOrder
        self.isActive = isActive
        self.createdAt = .now
        self.updatedAt = .now
        self.entries = []
    }
}

@Model
final class TemplateExercise {
    @Attribute(.unique) var id: UUID
    var orderIndex: Int
    var plannedSets: Int
    var repLower: Int
    var repUpper: Int
    var targetRIR: Int
    var restSeconds: Int
    var priorityRaw: String
    var template: WorkoutTemplate?
    var exercise: Exercise?

    init(
        orderIndex: Int,
        plannedSets: Int = 3,
        repLower: Int,
        repUpper: Int,
        targetRIR: Int = 2,
        restSeconds: Int,
        priority: ExercisePriority = .should,
        template: WorkoutTemplate? = nil,
        exercise: Exercise? = nil
    ) {
        self.id = UUID()
        self.orderIndex = orderIndex
        self.plannedSets = plannedSets
        self.repLower = repLower
        self.repUpper = repUpper
        self.targetRIR = targetRIR
        self.restSeconds = restSeconds
        self.priorityRaw = priority.rawValue
        self.template = template
        self.exercise = exercise
    }

    var priority: ExercisePriority {
        get { ExercisePriority(rawValue: priorityRaw) ?? .should }
        set { priorityRaw = newValue.rawValue }
    }
}

@Model
final class WorkoutSession {
    @Attribute(.unique) var id: UUID
    var templateID: UUID?
    var templateName: String
    var startedAt: Date
    var endedAt: Date?
    var statusRaw: String
    var availableMinutes: Int?
    var predictedDurationSeconds: Int
    var actualDurationSeconds: Int?
    var notes: String

    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise]

    init(
        templateID: UUID?,
        templateName: String,
        availableMinutes: Int?,
        predictedDurationSeconds: Int
    ) {
        self.id = UUID()
        self.templateID = templateID
        self.templateName = templateName
        self.startedAt = .now
        self.statusRaw = WorkoutStatus.active.rawValue
        self.availableMinutes = availableMinutes
        self.predictedDurationSeconds = predictedDurationSeconds
        self.notes = ""
        self.exercises = []
    }

    var status: WorkoutStatus {
        get { WorkoutStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }
}

@Model
final class SessionExercise {
    @Attribute(.unique) var id: UUID
    var exerciseID: UUID
    var exerciseName: String
    var orderIndex: Int
    var plannedSets: Int
    var repLower: Int
    var repUpper: Int
    var targetRIR: Int
    var plannedWeightKg: Double?
    var restSeconds: Int
    var priorityRaw: String
    var isSkipped: Bool
    var session: WorkoutSession?
    var exercise: Exercise?

    @Relationship(deleteRule: .cascade, inverse: \SetRecord.sessionExercise)
    var sets: [SetRecord]

    init(from templateEntry: TemplateExercise, plannedWeightKg: Double? = nil) {
        let source = templateEntry.exercise
        self.id = UUID()
        self.exerciseID = source?.id ?? UUID()
        self.exerciseName = source?.name ?? "不明な種目"
        self.orderIndex = templateEntry.orderIndex
        self.plannedSets = templateEntry.plannedSets
        self.repLower = templateEntry.repLower
        self.repUpper = templateEntry.repUpper
        self.targetRIR = templateEntry.targetRIR
        self.plannedWeightKg = plannedWeightKg
        self.restSeconds = templateEntry.restSeconds
        self.priorityRaw = templateEntry.priorityRaw
        self.isSkipped = false
        self.exercise = source
        self.sets = []
    }

    var priority: ExercisePriority {
        ExercisePriority(rawValue: priorityRaw) ?? .should
    }

    var completedSets: [SetRecord] {
        sets.filter { $0.completedAt != nil }.sorted { $0.setIndex < $1.setIndex }
    }
}

@Model
final class SetRecord {
    @Attribute(.unique) var id: UUID
    var exerciseID: UUID
    var setIndex: Int
    var kindRaw: String
    var weightKg: Double
    var repetitions: Int
    var rir: Int?
    var completedAt: Date?
    var restStartedAt: Date?
    var plannedRestEndAt: Date?
    var restEndedAt: Date?
    var actualRestSeconds: Int?
    var notes: String
    var sessionExercise: SessionExercise?

    init(
        exerciseID: UUID,
        setIndex: Int,
        kind: SetKind = .work,
        weightKg: Double,
        repetitions: Int,
        rir: Int?,
        completedAt: Date = .now,
        notes: String = ""
    ) {
        self.id = UUID()
        self.exerciseID = exerciseID
        self.setIndex = setIndex
        self.kindRaw = kind.rawValue
        self.weightKg = weightKg
        self.repetitions = repetitions
        self.rir = rir
        self.completedAt = completedAt
        self.notes = notes
    }
}
