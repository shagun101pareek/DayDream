import PencilKit
import UIKit

/// UIScrollView host around `PKCanvasView` so pinch-zoom / two-finger pan
/// never compete with single-finger stroke capture.
final class ZoomablePencilCanvasView: UIView, UIScrollViewDelegate, PKCanvasViewDelegate {
    let scrollView = UIScrollView()
    let canvasView = PKCanvasView()
    let paperView = UIView()
    let pdfBackgroundView = UIImageView()

    var pageSize: CGSize = CGSize(width: 834, height: 1112) {
        didSet { applyPageLayout() }
    }

    var onDrawingChange: ((PKDrawing) -> Void)?
    var onUndoStateChange: ((Bool, Bool) -> Void)?
    var allowsFingerDrawing: Bool = true {
        didSet { updateDrawingPolicy() }
    }

    private var isConfiguring = false
    private let blankPaperColor = UIColor(red: 0.99, green: 0.98, blue: 1.0, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureHierarchy()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureHierarchy()
    }

    func loadDrawing(_ drawing: PKDrawing) {
        isConfiguring = true
        defer {
            isConfiguring = false
            publishUndoState()
        }
        canvasView.drawing = drawing
        canvasView.undoManager?.removeAllActions()
    }

    func clearDrawing() {
        isConfiguring = true
        canvasView.drawing = PKDrawing()
        isConfiguring = false
        canvasView.undoManager?.removeAllActions()
        onDrawingChange?(canvasView.drawing)
        publishUndoState()
    }

    func setTool(_ tool: PKTool) {
        canvasView.tool = tool
    }

    func setPDFBackgroundImage(_ image: UIImage?) {
        pdfBackgroundView.image = image
        pdfBackgroundView.isHidden = image == nil
        paperView.backgroundColor = image == nil ? blankPaperColor : .white
    }

    func undo() {
        canvasView.undoManager?.undo()
        publishUndoState()
    }

    func redo() {
        canvasView.undoManager?.redo()
        publishUndoState()
    }

    func resetZoom(animated: Bool) {
        scrollView.setZoomScale(1, animated: animated)
        scrollView.setContentOffset(.zero, animated: animated)
    }

    func publishUndoState() {
        let manager = canvasView.undoManager
        onUndoStateChange?(manager?.canUndo ?? false, manager?.canRedo ?? false)
    }

    // MARK: - Setup

    private func configureHierarchy() {
        backgroundColor = UIColor(red: 0.90, green: 0.86, blue: 0.96, alpha: 1)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.delegate = self
        scrollView.minimumZoomScale = 0.5
        scrollView.maximumZoomScale = 4
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.decelerationRate = .fast
        addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        paperView.backgroundColor = blankPaperColor
        paperView.layer.cornerRadius = 18
        paperView.layer.cornerCurve = .continuous
        paperView.layer.shadowColor = UIColor(red: 0.58, green: 0.48, blue: 0.78, alpha: 1).cgColor
        paperView.layer.shadowOpacity = 0.18
        paperView.layer.shadowRadius = 16
        paperView.layer.shadowOffset = CGSize(width: 0, height: 8)
        scrollView.addSubview(paperView)

        pdfBackgroundView.contentMode = .scaleAspectFit
        pdfBackgroundView.isHidden = true
        pdfBackgroundView.backgroundColor = .white
        pdfBackgroundView.layer.cornerRadius = 18
        pdfBackgroundView.layer.cornerCurve = .continuous
        pdfBackgroundView.clipsToBounds = true
        paperView.addSubview(pdfBackgroundView)

        canvasView.translatesAutoresizingMaskIntoConstraints = true
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        canvasView.delegate = self
        canvasView.drawingPolicy = .anyInput
        canvasView.isScrollEnabled = false
        canvasView.alwaysBounceVertical = false
        canvasView.alwaysBounceHorizontal = false
        // Avoid forcing first-responder during init — wait until laid out.
        paperView.addSubview(canvasView)

        applyPageLayout()
        updateDrawingPolicy()
    }

    private func applyPageLayout() {
        let safeSize = CGSize(
            width: max(pageSize.width, 1),
            height: max(pageSize.height, 1)
        )
        paperView.frame = CGRect(origin: .zero, size: safeSize)
        pdfBackgroundView.frame = paperView.bounds
        canvasView.frame = paperView.bounds
        scrollView.contentSize = safeSize
        centerContentIfNeeded()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            _ = self?.canvasView.becomeFirstResponder()
        }
    }

    private func updateDrawingPolicy() {
        canvasView.drawingPolicy = allowsFingerDrawing ? .anyInput : .pencilOnly
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        centerContentIfNeeded()
    }

    private func centerContentIfNeeded() {
        let boundsSize = scrollView.bounds.size
        guard boundsSize.width > 0, boundsSize.height > 0 else { return }

        let contentWidth = pageSize.width * scrollView.zoomScale
        let contentHeight = pageSize.height * scrollView.zoomScale

        let horizontalInset = max(0, (boundsSize.width - contentWidth) * 0.5)
        let verticalInset = max(0, (boundsSize.height - contentHeight) * 0.5)

        scrollView.contentInset = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
    }

    // MARK: - UIScrollViewDelegate

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        paperView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerContentIfNeeded()
    }

    // MARK: - PKCanvasViewDelegate

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isConfiguring else { return }
        onDrawingChange?(canvasView.drawing)
        publishUndoState()
    }
}
