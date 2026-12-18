import Foundation
import Observation

enum AppDestination: Hashable {
    case library
    case notebook(id: UUID)
    case settings
}

@Observable
@MainActor
final class AppRouter {
    var path: [AppDestination] = []
    var selectedTab: RootTab = .library

    func navigate(to destination: AppDestination) {
        path.append(destination)
    }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    func popToRoot() {
        path.removeAll()
    }
}

enum RootTab: String, CaseIterable, Identifiable {
    case library
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: "Notebooks"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "books.vertical.fill"
        case .settings: "gearshape.fill"
        }
    }
}
