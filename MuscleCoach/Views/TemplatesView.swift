import SwiftData
import SwiftUI

struct TemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutTemplate.sortOrder) private var templates: [WorkoutTemplate]

    @State private var editingTemplate: WorkoutTemplate?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ExerciseLibraryView()
                    } label: {
                        Label("種目ライブラリ", systemImage: "books.vertical")
                    }
                }

                Section("テンプレート") {
                    if templates.isEmpty {
                        Text("右上の＋からメニューを作成してください。")
                            .foregroundStyle(.secondary)
                    }

                    ForEach(templates) { template in
                        Button {
                            editingTemplate = template
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(template.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(template.targetMusclesText.isEmpty ? "対象部位未設定" : template.targetMusclesText)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    Text("\(template.entries.count)種目")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !template.isActive {
                                    Text("非表示")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                duplicate(template)
                            } label: {
                                Label("複製", systemImage: "plus.square.on.square")
                            }
                            .tint(.indigo)
                        }
                    }
                    .onDelete(perform: deleteTemplates)
                    .onMove(perform: moveTemplates)
                }
            }
            .navigationTitle("メニュー")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        createTemplate()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("メニューを追加")
                }
            }
            .sheet(item: $editingTemplate) { template in
                NavigationStack {
                    TemplateEditorView(template: template)
                }
            }
        }
    }

    private func createTemplate() {
        let template = WorkoutTemplate(name: "新しいメニュー", sortOrder: templates.count)
        modelContext.insert(template)
        try? modelContext.save()
        editingTemplate = template
    }

    private func duplicate(_ source: WorkoutTemplate) {
        let copy = WorkoutTemplate(
            name: "\(source.name) コピー",
            targetMusclesText: source.targetMusclesText,
            tagsText: source.tagsText,
            sortOrder: templates.count,
            isActive: source.isActive
        )
        modelContext.insert(copy)

        for sourceEntry in source.entries.sorted(by: { $0.orderIndex < $1.orderIndex }) {
            let entry = TemplateExercise(
                orderIndex: sourceEntry.orderIndex,
                plannedSets: sourceEntry.plannedSets,
                repLower: sourceEntry.repLower,
                repUpper: sourceEntry.repUpper,
                targetRIR: sourceEntry.targetRIR,
                restSeconds: sourceEntry.restSeconds,
                priority: sourceEntry.priority,
                template: copy,
                exercise: sourceEntry.exercise
            )
            modelContext.insert(entry)
        }
        try? modelContext.save()
    }

    private func deleteTemplates(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(templates[index])
        }
        try? modelContext.save()
    }

    private func moveTemplates(from source: IndexSet, to destination: Int) {
        var reordered = templates
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, template) in reordered.enumerated() {
            template.sortOrder = index
        }
        try? modelContext.save()
    }
}

struct TemplateEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var template: WorkoutTemplate

    @State private var showingExercisePicker = false

    private var orderedEntries: [TemplateExercise] {
        template.entries.sorted { $0.orderIndex < $1.orderIndex }
    }

    var body: some View {
        Form {
            Section("基本情報") {
                TextField("メニュー名（例: 胸、Push）", text: $template.name)
                TextField("対象部位（例: 胸,肩）", text: $template.targetMusclesText)
                TextField("タグ（例: 短時間,高重量）", text: $template.tagsText)
                Toggle("ホームに表示", isOn: $template.isActive)
            }

            Section {
                if orderedEntries.isEmpty {
                    Text("種目を追加してください。")
                        .foregroundStyle(.secondary)
                }

                ForEach(orderedEntries) { entry in
                    TemplateExerciseEditorRow(entry: entry)
                }
                .onDelete(perform: deleteEntries)
                .onMove(perform: moveEntries)

                Button {
                    showingExercisePicker = true
                } label: {
                    Label("種目を追加", systemImage: "plus.circle")
                }
            } header: {
                Text("種目")
            } footer: {
                Text("並べ替え、セット数、回数帯、RIR、休憩、時間不足時の優先度を設定できます。")
            }
        }
        .navigationTitle("メニュー編集")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                EditButton()
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("完了") {
                    template.updatedAt = .now
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $showingExercisePicker) {
            ExercisePickerView { exercise in
                add(exercise)
                showingExercisePicker = false
            }
        }
    }

    private func add(_ exercise: Exercise) {
        let entry = TemplateExercise(
            orderIndex: orderedEntries.count,
            repLower: exercise.recommendedRepLower,
            repUpper: exercise.recommendedRepUpper,
            restSeconds: exercise.defaultRestSeconds,
            template: template,
            exercise: exercise
        )
        modelContext.insert(entry)
        template.updatedAt = .now
        try? modelContext.save()
    }

    private func deleteEntries(at offsets: IndexSet) {
        let entries = orderedEntries
        for index in offsets {
            modelContext.delete(entries[index])
        }
        normalizeEntryOrder()
        try? modelContext.save()
    }

    private func moveEntries(from source: IndexSet, to destination: Int) {
        var entries = orderedEntries
        entries.move(fromOffsets: source, toOffset: destination)
        for (index, entry) in entries.enumerated() {
            entry.orderIndex = index
        }
        template.updatedAt = .now
        try? modelContext.save()
    }

    private func normalizeEntryOrder() {
        for (index, entry) in orderedEntries.enumerated() {
            entry.orderIndex = index
        }
    }
}

private struct TemplateExerciseEditorRow: View {
    @Bindable var entry: TemplateExercise

    var body: some View {
        DisclosureGroup {
            Stepper("\(entry.plannedSets)セット", value: $entry.plannedSets, in: 1...10)
            Stepper("下限 \(entry.repLower)回", value: $entry.repLower, in: 1...50)
            Stepper("上限 \(entry.repUpper)回", value: $entry.repUpper, in: entry.repLower...50)
            Stepper("目標RIR \(entry.targetRIR)", value: $entry.targetRIR, in: 0...5)
            Stepper("休憩 \(entry.restSeconds)秒", value: $entry.restSeconds, in: 30...600, step: 15)
            Picker("優先度", selection: Binding(
                get: { entry.priority },
                set: { entry.priority = $0 }
            )) {
                ForEach(ExercisePriority.allCases) { priority in
                    Text(priority.label).tag(priority)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.exercise?.name ?? "不明な種目")
                    .font(.headline)
                Text("\(entry.plannedSets)セット・\(entry.repLower)〜\(entry.repUpper)回・休憩\(entry.restSeconds / 60)分\(entry.restSeconds % 60)秒")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var searchText = ""

    let onSelect: (Exercise) -> Void

    private var filtered: [Exercise] {
        exercises.filter {
            !$0.isArchived &&
            (searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText) || $0.primaryMusclesText.localizedCaseInsensitiveContains(searchText))
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { exercise in
                Button {
                    onSelect(exercise)
                } label: {
                    VStack(alignment: .leading) {
                        Text(exercise.name)
                            .foregroundStyle(.primary)
                        Text("\(exercise.primaryMusclesText)・\(exercise.equipment?.name ?? "器具未設定")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "種目・部位を検索")
            .navigationTitle("種目を選択")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

struct ExerciseLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    @State private var editingExercise: Exercise?

    var body: some View {
        List {
            ForEach(exercises.filter { !$0.isArchived }) { exercise in
                Button {
                    editingExercise = exercise
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(exercise.name)
                                .foregroundStyle(.primary)
                            Text("\(exercise.primaryMusclesText)・\(exercise.category.label)・\(exercise.equipment?.name ?? "器具未設定")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.tertiary)
                    }
                }
                .swipeActions {
                    Button("非表示") {
                        exercise.isArchived = true
                        try? modelContext.save()
                    }
                    .tint(.gray)
                }
            }
        }
        .navigationTitle("種目ライブラリ")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    let exercise = Exercise(
                        name: "新しい種目",
                        primaryMusclesText: "",
                        category: .compound,
                        recommendedRepLower: 8,
                        recommendedRepUpper: 12,
                        defaultRestSeconds: 120
                    )
                    modelContext.insert(exercise)
                    try? modelContext.save()
                    editingExercise = exercise
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editingExercise) { exercise in
            NavigationStack {
                ExerciseEditorView(exercise: exercise)
            }
        }
    }
}

private struct ExerciseEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Equipment.name) private var equipment: [Equipment]
    @Bindable var exercise: Exercise

    var body: some View {
        Form {
            Section("種目") {
                TextField("種目名", text: $exercise.name)
                TextField("主働筋（例: 胸）", text: $exercise.primaryMusclesText)
                TextField("補助筋（例: 上腕三頭筋,前肩）", text: $exercise.secondaryMusclesText)
                Picker("カテゴリ", selection: Binding(
                    get: { exercise.category },
                    set: { exercise.category = $0 }
                )) {
                    ForEach(ExerciseCategory.allCases) { category in
                        Text(category.label).tag(category)
                    }
                }
                Picker("器具", selection: $exercise.equipment) {
                    Text("未設定").tag(nil as Equipment?)
                    ForEach(equipment.filter(\.isAvailable)) { item in
                        Text(item.name).tag(Optional(item))
                    }
                }
            }

            Section("初期値") {
                Stepper("推奨回数 下限 \(exercise.recommendedRepLower)", value: $exercise.recommendedRepLower, in: 1...50)
                Stepper("推奨回数 上限 \(exercise.recommendedRepUpper)", value: $exercise.recommendedRepUpper, in: exercise.recommendedRepLower...50)
                Stepper("休憩 \(exercise.defaultRestSeconds)秒", value: $exercise.defaultRestSeconds, in: 30...600, step: 15)
                TextField(
                    "重量刻み（器具設定を使う場合は空欄）",
                    value: $exercise.minimumIncrementKgOverride,
                    format: .number
                )
                .keyboardType(.decimalPad)
            }
        }
        .navigationTitle("種目編集")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完了") {
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }
}
