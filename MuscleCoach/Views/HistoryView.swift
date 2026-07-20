import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]

    private var completedSessions: [WorkoutSession] {
        sessions.filter { $0.status == .completed }
    }

    var body: some View {
        NavigationStack {
            Group {
                if completedSessions.isEmpty {
                    ContentUnavailableView(
                        "履歴はまだありません",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("完了したトレーニングがここに表示されます。")
                    )
                } else {
                    List(completedSessions) { session in
                        NavigationLink {
                            WorkoutHistoryDetailView(session: session)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(session.templateName)
                                    .font(.headline)
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                HStack {
                                    Label("\(session.exercises.reduce(0) { $0 + $1.completedSets.count })セット", systemImage: "checkmark.circle")
                                    if let duration = session.actualDurationSeconds {
                                        Label("\(max(1, duration / 60))分", systemImage: "timer")
                                    }
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("履歴")
        }
    }
}

private struct WorkoutHistoryDetailView: View {
    let session: WorkoutSession

    private var exercises: [SessionExercise] {
        session.exercises.sorted { $0.orderIndex < $1.orderIndex }
    }

    var body: some View {
        List {
            Section("概要") {
                LabeledContent("開始", value: session.startedAt.formatted(date: .abbreviated, time: .shortened))
                if let endedAt = session.endedAt {
                    LabeledContent("終了", value: endedAt.formatted(date: .omitted, time: .shortened))
                }
                if let duration = session.actualDurationSeconds {
                    LabeledContent("所要時間", value: "\(max(1, duration / 60))分")
                }
                LabeledContent("完了セット", value: "\(exercises.reduce(0) { $0 + $1.completedSets.count })")
            }

            ForEach(exercises) { exercise in
                Section(exercise.exerciseName) {
                    if exercise.isSkipped && exercise.completedSets.isEmpty {
                        Text("スキップ")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(exercise.completedSets) { set in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Set \(set.setIndex)")
                                    .fontWeight(.semibold)
                                Spacer()
                                Text("\(String(format: "%.1f", set.weightKg))kg × \(set.repetitions)回")
                                Text("RIR \(set.rir.map(String.init) ?? "-")")
                                    .foregroundStyle(.secondary)
                            }
                            if let rest = set.actualRestSeconds {
                                Text("休憩 \(WorkoutRules.durationLabel(seconds: rest))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if !set.notes.isEmpty {
                                Text(set.notes)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(session.templateName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
