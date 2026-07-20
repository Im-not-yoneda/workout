import SwiftData
import SwiftUI

@main
struct MuscleCoachApp: App {
    private let container: ModelContainer = {
        let schema = Schema([
            AppSettings.self,
            Equipment.self,
            Exercise.self,
            WorkoutTemplate.self,
            TemplateExercise.self,
            WorkoutSession.self,
            SessionExercise.self,
            SetRecord.self
        ])

        do {
            return try ModelContainer(for: schema)
        } catch {
            fatalError("SwiftDataの初期化に失敗しました: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(.indigo)
                .task {
                    try? SeedData.installIfNeeded(in: container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
