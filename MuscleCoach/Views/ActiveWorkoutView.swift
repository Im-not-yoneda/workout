import SwiftData
import SwiftUI
import UIKit

struct ActiveWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SetRecord.completedAt, order: .reverse) private var allSets: [SetRecord]

    @Bindable var session: WorkoutSession
    @State private var timer = RestTimerCoordinator()
    @State private var weightKg = 0.0
    @State private var repetitions = 8
    @State private var rir = 2
    @State private var notes = ""
    @State private var showingAbandonConfirmation = false

    private var orderedExercises: [SessionExercise] {
        session.exercises.sorted { $0.orderIndex < $1.orderIndex }
    }

    private var currentExercise: SessionExercise? {
        orderedExercises.first {
            !$0.isSkipped && $0.completedSets.count < $0.plannedSets
        }
    }

    private var completedSetCount: Int {
        orderedExercises.reduce(0) { $0 + $1.completedSets.count }
    }

    private var plannedSetCount: Int {
        orderedExercises.reduce(0) { $0 + $1.plannedSets }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            ScrollView {
                VStack(spacing: 16) {
                    timeOverview(at: timeline.date)

                    if let suggestion = timeCutSuggestion(at: timeline.date) {
                        timeCutSuggestionCard(suggestion)
                    }

                    if timer.isActive {
                        restTimerCard
                    }

                    if let currentExercise {
                        currentExerciseCard(currentExercise)
                    } else {
                        completionCard
                    }

                    exerciseProgressList
                }
                .padding()
            }
        }
        .navigationTitle(session.templateName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("トレーニングを中断", role: .destructive) {
                        showingAbandonConfirmation = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog(
            "このトレーニングを中断しますか？",
            isPresented: $showingAbandonConfirmation,
            titleVisibility: .visible
        ) {
            Button("中断する", role: .destructive) { abandonWorkout() }
        }
        .task {
            recoverRestTimer()
            loadInputs(for: currentExercise)
        }
        .onChange(of: currentExercise?.id) { _, _ in
            loadInputs(for: currentExercise)
        }
    }

    private func timeOverview(at date: Date) -> some View {
        let elapsed = max(0, Int(date.timeIntervalSince(session.startedAt)))
        let remainingBudget = session.availableMinutes.map { max(0, $0 * 60 - elapsed) }
        let estimate = estimatedRemainingSeconds
        let status = WorkoutRules.status(
            remainingBudgetSeconds: remainingBudget,
            estimatedRemainingSeconds: estimate
        )

        return VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading) {
                    Text("経過時間")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(WorkoutRules.durationLabel(seconds: elapsed))
                        .font(.title2.monospacedDigit().bold())
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text(session.availableMinutes == nil ? "時間制限" : "残り時間")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(remainingBudget.map { WorkoutRules.durationLabel(seconds: $0) } ?? "なし")
                        .font(.title2.monospacedDigit().bold())
                }
            }

            ProgressView(value: Double(completedSetCount), total: Double(max(1, plannedSetCount)))

            HStack {
                Text("\(completedSetCount) / \(plannedSetCount)セット")
                Spacer()
                statusLabel(status)
            }
            .font(.subheadline)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func statusLabel(_ status: WorkoutTimeStatus) -> some View {
        switch status {
        case .noLimit:
            Label("予測残り約\(max(1, estimatedRemainingSeconds / 60))分", systemImage: "clock")
                .foregroundStyle(.secondary)
        case .onTrack(let spareSeconds):
            Label("完走見込み +\(spareSeconds / 60)分", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .overrun(let seconds):
            Label("約\((seconds + 59) / 60)分超過", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }

    private var restTimerCard: some View {
        VStack(spacing: 12) {
            Text("休憩")
                .font(.headline)
            Text(WorkoutRules.durationLabel(seconds: timer.secondsRemaining))
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())

            HStack {
                Button("−15秒") { timer.extend(by: -15); save() }
                    .buttonStyle(.bordered)
                Button("終了") { timer.finish(); save() }
                    .buttonStyle(.borderedProminent)
                Button("+15秒") { timer.extend(by: 15); save() }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }

    private func currentExerciseCard(_ exercise: SessionExercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.exerciseName)
                        .font(.title2.bold())
                    Text("セット \(exercise.completedSets.count + 1) / \(exercise.plannedSets) ・目標 \(exercise.repLower)〜\(exercise.repUpper)回・RIR \(exercise.targetRIR)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(exercise.priority.label)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.quaternary, in: Capsule())
            }

            Text(previousPerformanceText(for: exercise))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()

            HStack {
                Text("重量")
                Spacer()
                Button {
                    adjustWeight(for: exercise, direction: -1)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                }
                Text(String(format: "%.1f kg", weightKg))
                    .font(.headline.monospacedDigit())
                    .frame(minWidth: 90)
                Button {
                    adjustWeight(for: exercise, direction: 1)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                }
            }
            Stepper(value: $repetitions, in: 1...50) {
                LabeledContent("回数", value: "\(repetitions)回")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("RIR（あと何回できたか）")
                    .font(.subheadline)
                Picker("RIR", selection: $rir) {
                    ForEach(0...5, id: \.self) { value in
                        Text("\(value)").tag(value)
                    }
                }
                .pickerStyle(.segmented)
            }

            TextField("フォーム・痛み・体調メモ（任意）", text: $notes, axis: .vertical)
                .textFieldStyle(.roundedBorder)

            Button {
                completeSet(for: exercise)
            } label: {
                Label("セットを完了", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button("この種目の残りをスキップ") {
                skip(exercise)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
            .foregroundStyle(.secondary)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var completionCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)
            Text("予定したセットが完了しました")
                .font(.title2.bold())
            Button("トレーニングを終了") { finishWorkout() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }

    private var exerciseProgressList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日の進捗")
                .font(.headline)

            ForEach(orderedExercises) { exercise in
                HStack {
                    Image(systemName: exercise.isSkipped ? "forward.fill" : (exercise.completedSets.count >= exercise.plannedSets ? "checkmark.circle.fill" : "circle"))
                        .foregroundStyle(
                            exercise.completedSets.count >= exercise.plannedSets && !exercise.isSkipped
                                ? Color.green
                                : Color.secondary
                        )
                    Text(exercise.exerciseName)
                    Spacer()
                    Text(exercise.isSkipped ? "スキップ" : "\(exercise.completedSets.count)/\(exercise.plannedSets)")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var estimatedRemainingSeconds: Int {
        let remaining = orderedExercises.compactMap { exercise -> DurationExerciseInput? in
            guard !exercise.isSkipped else { return nil }
            let sets = max(0, exercise.plannedSets - exercise.completedSets.count)
            guard sets > 0 else { return nil }
            return DurationExerciseInput(sets: sets, restSeconds: exercise.restSeconds)
        }
        return WorkoutRules.estimatedDurationSeconds(for: remaining)
    }

    private func completeSet(for exercise: SessionExercise) {
        timer.finish()
        let record = SetRecord(
            exerciseID: exercise.exerciseID,
            setIndex: exercise.completedSets.count + 1,
            weightKg: weightKg,
            repetitions: repetitions,
            rir: rir,
            notes: notes
        )
        record.sessionExercise = exercise
        modelContext.insert(record)

        let hasRemainingAfterThis = orderedExercises.contains {
            !$0.isSkipped && $0.completedSets.count < $0.plannedSets
        }
        if hasRemainingAfterThis {
            timer.start(for: record, seconds: exercise.restSeconds)
        }

        UINotificationFeedbackGenerator().notificationOccurred(.success)
        notes = ""
        save()
        loadInputs(for: currentExercise)
    }

    private func skip(_ exercise: SessionExercise) {
        timer.finish()
        exercise.isSkipped = true
        save()
        loadInputs(for: currentExercise)
    }

    private func loadInputs(for exercise: SessionExercise?) {
        guard let exercise else { return }
        if let latest = exercise.completedSets.last {
            weightKg = latest.weightKg
            repetitions = latest.repetitions
            rir = exercise.targetRIR
        } else {
            weightKg = exercise.plannedWeightKg ?? previousSet(for: exercise)?.weightKg ?? 0
            repetitions = exercise.repLower
            rir = exercise.targetRIR
        }
        notes = ""
    }

    private func previousSet(for exercise: SessionExercise) -> SetRecord? {
        allSets.first {
            $0.exerciseID == exercise.exerciseID &&
            $0.sessionExercise?.session?.id != session.id &&
            $0.completedAt != nil
        }
    }

    private func previousPerformanceText(for exercise: SessionExercise) -> String {
        guard let previous = previousSet(for: exercise) else {
            return "前回記録なし"
        }
        let rirText = previous.rir.map(String.init) ?? "未入力"
        return "前回: \(String(format: "%.1f", previous.weightKg))kg × \(previous.repetitions)回・RIR \(rirText)"
    }

    private func adjustWeight(for sessionExercise: SessionExercise, direction: Int) {
        let equipment = sessionExercise.exercise?.equipment
        let options = equipment?.selectableWeights ?? []

        if !options.isEmpty {
            if direction > 0 {
                weightKg = options.first(where: { $0 > weightKg + 0.001 }) ?? options.last ?? weightKg
            } else {
                weightKg = options.last(where: { $0 < weightKg - 0.001 }) ?? options.first ?? 0
            }
            return
        }

        let increment = max(0.5, sessionExercise.exercise?.effectiveIncrementKg ?? 2.5)
        weightKg = max(0, WorkoutRules.rounded(weightKg + Double(direction) * increment, to: increment))
    }

    private struct TimeCutSuggestion {
        let exercise: SessionExercise
        let remainingSets: Int
        let savedSeconds: Int
    }

    private func timeCutSuggestion(at date: Date) -> TimeCutSuggestion? {
        guard let availableMinutes = session.availableMinutes else { return nil }
        let elapsed = max(0, Int(date.timeIntervalSince(session.startedAt)))
        let remainingBudget = max(0, availableMinutes * 60 - elapsed)
        guard estimatedRemainingSeconds > remainingBudget else { return nil }

        let candidates = orderedExercises
            .filter { !$0.isSkipped && $0.completedSets.count < $0.plannedSets && $0.priority != .must }
            .sorted {
                let leftRank = $0.priority == .optional ? 0 : 1
                let rightRank = $1.priority == .optional ? 0 : 1
                return leftRank == rightRank ? $0.orderIndex > $1.orderIndex : leftRank < rightRank
            }
        guard let candidate = candidates.first else { return nil }
        let remainingSets = candidate.plannedSets - candidate.completedSets.count
        let saved = remainingSets * WorkoutRules.defaultSetExecutionSeconds
            + max(0, remainingSets - 1) * candidate.restSeconds
        return TimeCutSuggestion(exercise: candidate, remainingSets: remainingSets, savedSeconds: saved)
    }

    private func timeCutSuggestionCard(_ suggestion: TimeCutSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("時間調整の提案", systemImage: "scissors")
                .font(.headline)
                .foregroundStyle(.orange)
            Text("\(suggestion.exercise.exerciseName)の残り\(suggestion.remainingSets)セットを省略すると、約\(max(1, suggestion.savedSeconds / 60))分短縮できます。必須種目は維持します。")
                .font(.subheadline)
            Button("この提案を適用") {
                skip(suggestion.exercise)
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }

    private func recoverRestTimer() {
        guard let activeRest = orderedExercises
            .flatMap(\.sets)
            .filter({ $0.restStartedAt != nil && $0.restEndedAt == nil })
            .max(by: { ($0.restStartedAt ?? .distantPast) < ($1.restStartedAt ?? .distantPast) }) else { return }
        timer.recover(from: activeRest)
        save()
    }

    private func finishWorkout() {
        timer.finish()
        let now = Date()
        session.endedAt = now
        session.actualDurationSeconds = max(0, Int(now.timeIntervalSince(session.startedAt)))
        session.status = .completed
        save()
        dismiss()
    }

    private func abandonWorkout() {
        timer.finish()
        let now = Date()
        session.endedAt = now
        session.actualDurationSeconds = max(0, Int(now.timeIntervalSince(session.startedAt)))
        session.status = .abandoned
        save()
        dismiss()
    }

    private func save() {
        try? modelContext.save()
    }
}
