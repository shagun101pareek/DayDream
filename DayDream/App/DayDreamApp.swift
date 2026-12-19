import SwiftUI

@main
struct DayDreamApp: App {
    @State private var environment = AppEnvironment()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .preferredColorScheme(nil)
                .task {
                    _ = try? await environment.persistence.verifyIntegrity()
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .background || newPhase == .inactive else { return }
            Task { await environment.flushPendingWork() }
        }
    }
}
