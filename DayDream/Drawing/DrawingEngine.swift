import Foundation
import CoreGraphics

/// Drawing metrics and PencilKit host policy. Page drawings live in `DocumentEngine`.
@MainActor
protocol DrawingEngineServing: AnyObject {
    var supportsPencilInput: Bool { get }
    var defaultPageSize: CGSize { get }
    var minimumZoomScale: CGFloat { get }
    var maximumZoomScale: CGFloat { get }
}

@MainActor
final class DrawingEngine: DrawingEngineServing {
    private(set) var supportsPencilInput = true

    let defaultPageSize = PageSize.defaultPortrait.cgSize
    let minimumZoomScale: CGFloat = 0.5
    let maximumZoomScale: CGFloat = 4.0
}
