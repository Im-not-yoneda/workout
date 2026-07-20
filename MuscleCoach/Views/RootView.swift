import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("今日", systemImage: "figure.strengthtraining.traditional") }

            TemplatesView()
                .tabItem { Label("メニュー", systemImage: "list.bullet.rectangle") }

            EquipmentListView()
                .tabItem { Label("器具", systemImage: "dumbbell") }

            HistoryView()
                .tabItem { Label("履歴", systemImage: "clock.arrow.circlepath") }
        }
    }
}
