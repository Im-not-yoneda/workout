import Foundation
import SwiftData

@MainActor
enum SeedData {
    static func installIfNeeded(in context: ModelContext) throws {
        if try context.fetchCount(FetchDescriptor<AppSettings>()) == 0 {
            context.insert(AppSettings())
        }

        guard try context.fetchCount(FetchDescriptor<Equipment>()) == 0 else { return }

        let barbell = Equipment(name: "バーベル", category: "フリーウェイト", minimumIncrementKg: 2.5)
        let dumbbell = Equipment(name: "ダンベル", category: "フリーウェイト", minimumIncrementKg: 2.0)
        let cable = Equipment(name: "ケーブル", category: "マシン", minimumIncrementKg: 2.5)
        let machine = Equipment(name: "マシン", category: "マシン", minimumIncrementKg: 5.0)
        let bodyweight = Equipment(name: "自重", category: "自重", minimumIncrementKg: 0)
        [barbell, dumbbell, cable, machine, bodyweight].forEach(context.insert)

        let exercises = [
            Exercise(name: "ベンチプレス", primaryMusclesText: "胸", secondaryMusclesText: "上腕三頭筋,前肩", category: .compound, recommendedRepLower: 6, recommendedRepUpper: 10, defaultRestSeconds: 180, equipment: barbell),
            Exercise(name: "インクラインダンベルプレス", primaryMusclesText: "胸", secondaryMusclesText: "上腕三頭筋,前肩", category: .compound, recommendedRepLower: 8, recommendedRepUpper: 12, defaultRestSeconds: 150, equipment: dumbbell),
            Exercise(name: "ショルダープレス", primaryMusclesText: "肩", secondaryMusclesText: "上腕三頭筋", category: .compound, recommendedRepLower: 6, recommendedRepUpper: 10, defaultRestSeconds: 150, equipment: dumbbell),
            Exercise(name: "サイドレイズ", primaryMusclesText: "肩", category: .isolation, recommendedRepLower: 10, recommendedRepUpper: 15, defaultRestSeconds: 75, equipment: dumbbell),
            Exercise(name: "トライセプスプッシュダウン", primaryMusclesText: "上腕三頭筋", category: .isolation, recommendedRepLower: 10, recommendedRepUpper: 15, defaultRestSeconds: 75, equipment: cable),
            Exercise(name: "ラットプルダウン", primaryMusclesText: "背中", secondaryMusclesText: "上腕二頭筋", category: .compound, recommendedRepLower: 8, recommendedRepUpper: 12, defaultRestSeconds: 150, equipment: cable),
            Exercise(name: "シーテッドロー", primaryMusclesText: "背中", secondaryMusclesText: "上腕二頭筋", category: .compound, recommendedRepLower: 8, recommendedRepUpper: 12, defaultRestSeconds: 150, equipment: cable),
            Exercise(name: "バーベルロウ", primaryMusclesText: "背中", secondaryMusclesText: "上腕二頭筋", category: .compound, recommendedRepLower: 6, recommendedRepUpper: 10, defaultRestSeconds: 180, equipment: barbell),
            Exercise(name: "ダンベルカール", primaryMusclesText: "上腕二頭筋", category: .isolation, recommendedRepLower: 8, recommendedRepUpper: 12, defaultRestSeconds: 75, equipment: dumbbell),
            Exercise(name: "スクワット", primaryMusclesText: "脚", secondaryMusclesText: "臀部", category: .compound, recommendedRepLower: 5, recommendedRepUpper: 8, defaultRestSeconds: 180, equipment: barbell),
            Exercise(name: "レッグプレス", primaryMusclesText: "脚", secondaryMusclesText: "臀部", category: .compound, recommendedRepLower: 8, recommendedRepUpper: 12, defaultRestSeconds: 150, equipment: machine),
            Exercise(name: "ルーマニアンデッドリフト", primaryMusclesText: "ハムストリング", secondaryMusclesText: "臀部,背中", category: .compound, recommendedRepLower: 6, recommendedRepUpper: 10, defaultRestSeconds: 180, equipment: barbell),
            Exercise(name: "レッグカール", primaryMusclesText: "ハムストリング", category: .isolation, recommendedRepLower: 10, recommendedRepUpper: 15, defaultRestSeconds: 90, equipment: machine),
            Exercise(name: "カーフレイズ", primaryMusclesText: "ふくらはぎ", category: .isolation, recommendedRepLower: 10, recommendedRepUpper: 15, defaultRestSeconds: 75, equipment: machine)
        ]
        exercises.forEach(context.insert)

        let byName = Dictionary(uniqueKeysWithValues: exercises.map { ($0.name, $0) })
        createTemplate(
            name: "Push",
            muscles: "胸,肩,上腕三頭筋",
            exerciseNames: ["ベンチプレス", "インクラインダンベルプレス", "サイドレイズ", "トライセプスプッシュダウン"],
            lookup: byName,
            context: context
        )
        createTemplate(
            name: "Pull",
            muscles: "背中,上腕二頭筋",
            exerciseNames: ["ラットプルダウン", "シーテッドロー", "バーベルロウ", "ダンベルカール"],
            lookup: byName,
            context: context
        )
        createTemplate(
            name: "Legs",
            muscles: "脚,臀部,ハムストリング",
            exerciseNames: ["スクワット", "レッグプレス", "ルーマニアンデッドリフト", "レッグカール"],
            lookup: byName,
            context: context
        )

        try context.save()
    }

    private static func createTemplate(
        name: String,
        muscles: String,
        exerciseNames: [String],
        lookup: [String: Exercise],
        context: ModelContext
    ) {
        let template = WorkoutTemplate(name: name, targetMusclesText: muscles, tagsText: name)
        context.insert(template)

        for (index, name) in exerciseNames.enumerated() {
            guard let exercise = lookup[name] else { continue }
            let entry = TemplateExercise(
                orderIndex: index,
                repLower: exercise.recommendedRepLower,
                repUpper: exercise.recommendedRepUpper,
                restSeconds: exercise.defaultRestSeconds,
                priority: index == 0 ? .must : (index == exerciseNames.count - 1 ? .optional : .should),
                template: template,
                exercise: exercise
            )
            context.insert(entry)
        }
    }
}
