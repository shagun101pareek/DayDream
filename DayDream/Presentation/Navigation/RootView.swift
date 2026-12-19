import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var router = environment.router

        TabView(selection: $router.selectedTab) {
            NavigationStack(path: $router.path) {
                NotebookLibraryView()
                    .navigationDestination(for: AppDestination.self) { destination in
                        switch destination {
                        case .library:
                            NotebookLibraryView()
                        case .notebook(let id):
                            NotebookEditorView(notebookID: id)
                        case .settings:
                            SettingsView()
                        }
                    }
            }
            .tabItem {
                Label(RootTab.library.title, systemImage: RootTab.library.systemImage)
            }
            .tag(RootTab.library)

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label(RootTab.settings.title, systemImage: RootTab.settings.systemImage)
            }
            .tag(RootTab.settings)
        }
        .tint(DayDreamTheme.Colors.accent)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(DayDreamTheme.Colors.bubble.opacity(0.92), for: .tabBar)
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment())
}
