import SwiftData
import SwiftUI

struct EquipmentListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Equipment.name) private var equipment: [Equipment]

    @State private var editingEquipment: Equipment?
    @State private var showUnavailable = false

    private var visibleEquipment: [Equipment] {
        equipment.filter { showUnavailable || $0.isAvailable }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("使用しない器具も表示", isOn: $showUnavailable)
                }

                Section("利用できる器具") {
                    ForEach(visibleEquipment) { item in
                        Button {
                            editingEquipment = item
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(item.minimumIncrementKg > 0 ? "基本の重量刻み \(item.minimumIncrementKg.formatted())kg" : "重量刻みなし")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !item.isAvailable {
                                    Text("使用しない")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .swipeActions {
                            Button(item.isAvailable ? "無効" : "有効") {
                                item.isAvailable.toggle()
                                try? modelContext.save()
                            }
                            .tint(item.isAvailable ? .gray : .green)
                        }
                    }
                }
            }
            .navigationTitle("器具")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let item = Equipment(name: "新しい器具")
                        modelContext.insert(item)
                        try? modelContext.save()
                        editingEquipment = item
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("器具を追加")
                }
            }
            .sheet(item: $editingEquipment) { item in
                NavigationStack {
                    EquipmentEditorView(equipment: item)
                }
            }
        }
    }
}

private struct EquipmentEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var equipment: Equipment

    var body: some View {
        Form {
            Section("基本情報") {
                TextField("器具名", text: $equipment.name)
                TextField("カテゴリ", text: $equipment.category)
                Toggle("この器具を利用できる", isOn: $equipment.isAvailable)
            }

            Section {
                TextField("重量刻み（kg）", value: $equipment.minimumIncrementKg, format: .number)
                    .keyboardType(.decimalPad)
                TextField("選択可能重量（例: 4,6,8,10）", text: $equipment.selectableWeightsCSV)
                    .keyboardType(.numbersAndPunctuation)
            } header: {
                Text("重量")
            } footer: {
                Text("固定重量のダンベルや段階式マシンは、選択可能重量をカンマ区切りで設定できます。")
            }

            Section("メモ") {
                TextField("任意", text: $equipment.notes, axis: .vertical)
            }
        }
        .navigationTitle("器具編集")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完了") {
                    equipment.minimumIncrementKg = max(0, equipment.minimumIncrementKg)
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }
}
