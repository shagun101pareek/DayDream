import Foundation
import Observation

/// Shared application services. Modules receive dependencies through this container
/// rather than reaching into singletons.
@Observable
@MainActor
final class AppEnvironment {
    let persistence: PersistenceServing
    let sync: SyncServing
    let drawing: DrawingEngineServing

    var router = AppRouter()

    init(
        persistence: PersistenceServing = LocalPersistenceService(),
        sync: SyncServing = SyncService(),
        drawing: DrawingEngineServing = DrawingEngine()
    ) {
        self.persistence = persistence
        self.sync = sync
        self.drawing = drawing
    }
}
