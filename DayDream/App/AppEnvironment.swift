import Foundation
import Observation

/// Shared application services. Modules receive dependencies through this container
/// rather than reaching into singletons.
@Observable
@MainActor
final class AppEnvironment {
    let server: ServerEnvironment
    let persistence: PersistenceServing
    let sync: SyncServing
    let collaboration: CollaborationServing
    let drawing: DrawingEngineServing
    let documents: DocumentEngine
    let library: NotebookLibraryStore
    let api: APIClient
    let auth: AuthStore

    var router = AppRouter()

    init(
        persistence: PersistenceServing = LocalPersistenceService.makeDefault(),
        drawing: DrawingEngineServing = DrawingEngine(),
        server: ServerEnvironment = .current,
        api: APIClient? = nil
    ) {
        self.server = server
        self.persistence = persistence
        self.drawing = drawing
        let resolvedAPI = api ?? APIClient(configuration: server.apiConfiguration)
        self.api = resolvedAPI
        self.auth = AuthStore(api: resolvedAPI, serverHost: server.displayHost)
        self.library = NotebookLibraryStore(persistence: persistence)
        let syncService = SyncService(
            api: resolvedAPI,
            auth: auth,
            persistence: persistence,
            library: library
        )
        self.sync = syncService
        let collab = CollaborationService(
            api: resolvedAPI,
            auth: auth,
            wsBaseURL: server.collabWebSocketURL
        )
        self.collaboration = collab
        let documentEngine = DocumentEngine(
            persistence: persistence,
            sync: syncService,
            collaboration: collab
        )
        self.documents = documentEngine
        collab.remoteOpHandler = { [weak documentEngine] op in
            documentEngine?.applyRemoteOp(op)
        }
        collab.currentPageIDProvider = { [weak documentEngine] in
            documentEngine?.currentPageID?.rawValue
        }
    }

    func flushPendingWork() async {
        await documents.saveIfNeeded()
        await sync.processPendingOps()
    }
}
