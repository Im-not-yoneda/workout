import SwiftData
import SwiftUI

struct StartWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allSets: [SetRecord]

    let template: WorkoutTemplate
    let onStarted: (WorkoutSession) -> Void

    @State private var selectedMinutes: Int? = 60
    @State private var customMinutes = 60
    @State private var usesCustomTime = false

    private var availableEntries: [TemplateExercise] {
        template.entries
            .filter { $0.exercise?.equipment?.isAvailable ?? true }
            .sorted { $0.orderIndex < $1.orderIndex }
    }

    private var predictionSeconds: Int {
        WorkoutRules.estimatedDurationSeconds(
            for: availableEntries.map {
                DurationExerciseInput(sets: $0.plannedSets, restSeconds: $0.restSeconds)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("今日使える時間") {
                    HStack {
                        ForEach([45, 60, 90], id: \.self) { minutes in
                            Button("\(minutes)分") {
                                selectedMinutes = minutes
                                usesCustomTime = false
                            }
                            .buttonStyle(.bordered)
                            .tint(selectedMinutes == minutes && !usesCustomTime ? .indigo : .gray)
                        }
                    }

                    Toggle("カスタム", isOn: $usesCustomTime)
                    if usesCustomTime {
                        Stepper("\(customMinutes)分", value: $customMinutes, in: 15...180, step: 5)
                    }

                    Button("時間を設定しない") {
                        selectedMinutes = nil
                        usesCustomTime = false
                    }
                    .foregroundStyle(selectedMinutes == nil && !usesCustomTime ? .indigo : .primary)
                }

                Section("予測") {
                    LabeledContent("メニュー", value: template.name)
                    LabeledContent("種目数", value: "\(availableEntries.count)")
                    LabeledContent("予測時間", value: "約\(max(1, predictionSeconds / 60))分")

                    if let limit = effectiveMinutes, predictionSeconds > limit * 60 {
                        Label(
                            "約\((predictionSeconds - limit * 60 + 59) / 60)分超過する見込みです。開始後に優先度の低い種目から調整できます。",
                            systemImage: "exclamationmark.triangle"
                        )
                        .foregroundStyle(.orange)
                    }
                }

                Section("実施種目") {
                    ForEach(availableEntries) { entry in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(entry.exercise?.name ?? "不明な種目")
                                Text("\(entry.plannedSets)セット・\(entry.repLower)〜\(entry.repUpper)回・RIR \(entry.targetRIR)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(entry.priority.label)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                }
            }
            .navigationTitle("開始前の確認")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("開始") { startWorkout() }
                        .fontWeight(.semibold)
                        .disabled(availableEntries.isEmpty)
                }
            }
        }
    }

    private var effectiveMinutes: Int? {
        usesCustomTime ? customMinutes : selectedMinutes
    }

    private func startWorkout() {
        let session = WorkoutSession(
            templateID: template.id,
            templateName: template.name,
            availableMinutes: effectiveMinutes,
            predictedDurationSeconds: predictionSeconds
        )
        modelContext.insert(session)

        for entry in availableEntries {
            let lastSet = allSets
                .filter { $0.exerciseID == entry.exercise?.id && $0.completedAt != nil }
                .max { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }

            let plannedWeight: Double?
            if let lastSet, let exercise = entry.exercise {
                plannedWeight = WorkoutRules.recommendedWeight(
                    previousWeightKg: lastSet.weightKg,
                    repetitions: lastSet.repetitions,
                    rir: lastSet.rir ?? 0,
                    repLower: entry.repLower,
                    repUpper: entry.repUpper,
                    targetRIR: entry.targetRIR,
                    incrementKg: exercise.effectiveIncrementKg
                )
            } else {
                plannedWeight = nil
            }

            let sessionExercise = SessionExercise(from: entry, plannedWeightKg: plannedWeight)
            sessionExercise.session = session
            modelContext.insert(sessionExercise)
        }

        try? modelContext.save()
        Task { await RestNotificationScheduler.requestAuthorization() }
        dismiss()
        onStarted(session)
    }
}
