import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \WorkoutTemplate.sortOrder) private var templates: [WorkoutTemplate]
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]

    @State private var startingTemplate: WorkoutTemplate?
    @State private var selectedSession: WorkoutSession?

    private var activeSession: WorkoutSession? {
        sessions.first { $0.status == .active }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    if let activeSession {
                        activeSessionCard(activeSession)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("メニューを選ぶ")
                            .font(.title2.bold())

                        if templates.filter(\.isActive).isEmpty {
                            ContentUnavailableView(
                                "メニューがありません",
                                systemImage: "list.bullet.rectangle",
                                description: Text("「メニュー」タブから自由な分割で作成できます。")
                            )
                        } else {
                            ForEach(templates.filter(\.isActive)) { template in
                                Button {
                                    startingTemplate = template
                                } label: {
                                    TemplateStartCard(template: template)
                                }
                                .buttonStyle(.plain)
                                .disabled(activeSession != nil)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("今日のトレーニング")
            .navigationDestination(item: $selectedSession) { session in
                ActiveWorkoutView(session: session)
            }
            .sheet(item: $startingTemplate) { template in
                StartWorkoutView(template: template) { session in
                    selectedSession = session
                }
            }
        }
    }

    private func activeSessionCard(_ session: WorkoutSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("進行中", systemImage: "timer")
                .font(.caption.bold())
                .foregroundStyle(.orange)
            Text(session.templateName)
                .font(.title2.bold())
            Text("開始: \(session.startedAt.formatted(date: .omitted, time: .shortened))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("トレーニングに戻る") {
                selectedSession = session
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct TemplateStartCard: View {
    let template: WorkoutTemplate

    private var entries: [TemplateExercise] {
        template.entries.sorted { $0.orderIndex < $1.orderIndex }
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(.indigo.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(template.name)
                    .font(.headline)
                Text(template.targetMusclesText.isEmpty ? "対象部位未設定" : template.targetMusclesText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(entries.count)種目・\(entries.reduce(0) { $0 + $1.plannedSets })セット")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
