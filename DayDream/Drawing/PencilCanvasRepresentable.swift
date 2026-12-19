import PencilKit
import SwiftUI
import UIKit

/// SwiftUI bridge to the zoomable PencilKit host.
struct PencilCanvasRepresentable: UIViewRepresentable {
    var pageID: UUID
    var pageSize: CGSize
    var minimumZoomScale: CGFloat
    var maximumZoomScale: CGFloat
    var allowsFingerDrawing: Bool
    var tool: PKTool
    var drawing: PKDrawing
    var pdfBackgroundImage: UIImage?
    var clearToken: UUID
    var resetZoomToken: UUID
    var undoToken: UUID
    var redoToken: UUID
    var remoteDrawingToken: UUID
    var onDrawingChange: (PKDrawing) -> Void
    var onUndoStateChange: (Bool, Bool) -> Void

    func makeUIView(context: Context) -> ZoomablePencilCanvasView {
        let view = ZoomablePencilCanvasView()
        view.pageSize = pageSize
        view.scrollView.minimumZoomScale = minimumZoomScale
        view.scrollView.maximumZoomScale = maximumZoomScale
        view.allowsFingerDrawing = allowsFingerDrawing
        view.setTool(tool)
        view.setPDFBackgroundImage(pdfBackgroundImage)
        view.loadDrawing(drawing)
        view.onDrawingChange = { drawing in
            context.coordinator.onDrawingChange(drawing)
        }
        view.onUndoStateChange = { canUndo, canRedo in
            context.coordinator.onUndoStateChange(canUndo, canRedo)
        }
        context.coordinator.pageID = pageID
        context.coordinator.clearToken = clearToken
        context.coordinator.resetZoomToken = resetZoomToken
        context.coordinator.undoToken = undoToken
        context.coordinator.redoToken = redoToken
        context.coordinator.remoteDrawingToken = remoteDrawingToken
        DispatchQueue.main.async {
            view.publishUndoState()
        }
        return view
    }

    func updateUIView(_ uiView: ZoomablePencilCanvasView, context: Context) {
        context.coordinator.onDrawingChange = onDrawingChange
        context.coordinator.onUndoStateChange = onUndoStateChange
        uiView.onDrawingChange = { drawing in
            context.coordinator.onDrawingChange(drawing)
        }
        uiView.onUndoStateChange = { canUndo, canRedo in
            context.coordinator.onUndoStateChange(canUndo, canRedo)
        }

        if context.coordinator.pageID != pageID {
            context.coordinator.pageID = pageID
            context.coordinator.remoteDrawingToken = remoteDrawingToken
            uiView.setPDFBackgroundImage(pdfBackgroundImage)
            uiView.loadDrawing(drawing)
            uiView.resetZoom(animated: false)
            DispatchQueue.main.async {
                uiView.publishUndoState()
            }
        } else if context.coordinator.remoteDrawingToken != remoteDrawingToken {
            context.coordinator.remoteDrawingToken = remoteDrawingToken
            uiView.loadDrawing(drawing)
            DispatchQueue.main.async {
                uiView.publishUndoState()
            }
        } else if context.coordinator.pdfImageIdentity != pdfImageIdentity {
            context.coordinator.pdfImageIdentity = pdfImageIdentity
            uiView.setPDFBackgroundImage(pdfBackgroundImage)
        }

        uiView.pageSize = pageSize
        uiView.scrollView.minimumZoomScale = minimumZoomScale
        uiView.scrollView.maximumZoomScale = maximumZoomScale
        uiView.allowsFingerDrawing = allowsFingerDrawing
        uiView.setTool(tool)

        if context.coordinator.clearToken != clearToken {
            context.coordinator.clearToken = clearToken
            uiView.clearDrawing()
        }

        if context.coordinator.resetZoomToken != resetZoomToken {
            context.coordinator.resetZoomToken = resetZoomToken
            uiView.resetZoom(animated: true)
        }

        if context.coordinator.undoToken != undoToken {
            context.coordinator.undoToken = undoToken
            uiView.undo()
        }

        if context.coordinator.redoToken != redoToken {
            context.coordinator.redoToken = redoToken
            uiView.redo()
        }
    }

    private var pdfImageIdentity: Int {
        pdfBackgroundImage?.hashValue ?? 0
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onDrawingChange: onDrawingChange,
            onUndoStateChange: onUndoStateChange
        )
    }

    final class Coordinator {
        var pageID: UUID?
        var clearToken: UUID?
        var resetZoomToken: UUID?
        var undoToken: UUID?
        var redoToken: UUID?
        var remoteDrawingToken: UUID?
        var pdfImageIdentity: Int = 0
        var onDrawingChange: (PKDrawing) -> Void
        var onUndoStateChange: (Bool, Bool) -> Void

        init(
            onDrawingChange: @escaping (PKDrawing) -> Void,
            onUndoStateChange: @escaping (Bool, Bool) -> Void
        ) {
            self.onDrawingChange = onDrawingChange
            self.onUndoStateChange = onUndoStateChange
        }
    }
}
