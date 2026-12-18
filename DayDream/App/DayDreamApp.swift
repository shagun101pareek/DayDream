import SwiftUI

@main
struct DayDreamApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .preferredColorScheme(nil)
        }
    }
}
