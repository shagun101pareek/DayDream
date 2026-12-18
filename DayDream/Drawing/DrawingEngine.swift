import Foundation

/// Contract for the drawing engine. PencilKit integration lands on Day 3–4.
@MainActor
protocol DrawingEngineServing: AnyObject {
    var supportsPencilInput: Bool { get }
    func resetCanvas()
}

@MainActor
final class DrawingEngine: DrawingEngineServing {
    private(set) var supportsPencilInput = true

    func resetCanvas() {
        // Implemented when PencilKit canvas is wired (Day 3).
    }
}
