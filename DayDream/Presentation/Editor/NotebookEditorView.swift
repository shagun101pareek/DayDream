import PencilKit
import SwiftUI
import UniformTypeIdentifiers

/// Handwriting editor with multi-page documents, tools, and PDF annotation.
struct NotebookEditorView: View {
    @Environment(AppEnvironment.self) private var environment
    let notebookID: UUID

    @State private var toolState = DrawingToolState()
    @State private var allowsFingerDrawing = true
    @State private var canUndo = false
    @State private var canRedo = false
    @State private var clearToken = UUID()
    @State private var resetZoomToken = UUID()
    @State private var undoToken = UUID()
    @State private var redoToken = UUID()
    @State private var showClearConfirm = false
    @State private var showDeletePageConfirm = false
    @State private var pagePendingDelete: PageID?
    @State private var canvasAppeared = false
    @State private var showPDFImporter = false
    @State private var exportURL: URL?
    @State private var showExporter = false
    @State private var pdfBackgroundImage: UIImage?
    @State private var pagePreviewImages: [UUID: UIImage] = [:]
    @State private var showGoToPage = false

    private var notebook: NotebookSummary? {
        environment.library.notebook(id: notebookID)
    }

    private var documents: DocumentEngine {
        environment.documents
    }

    private var drawingMetrics: DrawingEngineServing {
        environment.drawing
    }

    var body: some View {
        ZStack {
            editorBackdrop
            canvasLayer
            overlayChrome
        }
        .ignoresSafeArea(edges: .bottom)
        .navigationTitle(notebook?.title ?? documents.document?.title ?? "Notebook")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .task(id: notebookID) {
            await openDocument()
            DayDreamHaptics.light()
            if environment.auth.isSignedIn {
                await environment.collaboration.joinNotebook(notebookID)
            }
        }
        .task(id: documents.currentPageID?.rawValue) {
            await loadPDFBackground()
        }
        .task(id: pagePreviewTaskKey) {
            await loadPagePreviews()
        }
        .confirmationDialog("Go to page", isPresented: $showGoToPage, titleVisibility: .visible) {
            ForEach(documents.pages) { page in
                Button("Page \(page.index + 1)") {
                    selectPage(page.id)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onDisappear {
            Task {
                await environment.collaboration.leaveNotebook()
                await documents.close()
            }
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            handlePDFImport(result)
        }
        .sheet(isPresented: $showExporter) {
            if let exportURL {
                ActivityView(activityItems: [exportURL])
            }
        }
        .alert("Clear this page?", isPresented: $showClearConfirm) {
            Button("Clear", role: .destructive) { clearCurrentPage() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Handwriting on this page will be removed. The PDF underneath stays.")
        }
        .alert("Delete this page?", isPresented: $showDeletePageConfirm) {
            Button("Delete", role: .destructive) { deletePendingPage() }
            Button("Cancel", role: .cancel) { pagePendingDelete = nil }
        } message: {
            Text("This page and its drawing will be removed from the notebook.")
        }
        .alert(
            "Something went wrong",
            isPresented: errorAlertBinding
        ) {
            Button("OK", role: .cancel) { documents.clearError() }
        } message: {
            Text(documents.lastErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private var canvasLayer: some View {
        if documents.isLoading && documents.document == nil {
            ProgressView()
                .tint(DayDreamTheme.Colors.accent)
        } else if let page = documents.currentPage {
            PencilCanvasRepresentable(
                pageID: page.id.rawValue,
                pageSize: page.size.cgSize,
                minimumZoomScale: drawingMetrics.minimumZoomScale,
                maximumZoomScale: drawingMetrics.maximumZoomScale,
                allowsFingerDrawing: allowsFingerDrawing,
                tool: toolState.makePKTool(),
                drawing: documents.currentDrawing(),
                pdfBackgroundImage: pdfBackgroundImage,
                clearToken: clearToken,
                resetZoomToken: resetZoomToken,
                undoToken: undoToken,
                redoToken: redoToken,
                remoteDrawingToken: documents.remoteDrawingToken,
                onDrawingChange: { drawing in
                    documents.updateCurrentDrawing(drawing)
                },
                onUndoStateChange: { undo, redo in
                    canUndo = undo
                    canRedo = redo
                }
            )
            .id(page.id.rawValue)
            .opacity(canvasAppeared ? 1 : 0)
            .scaleEffect(canvasAppeared ? 1 : 0.985)
        }
    }

    private var overlayChrome: some View {
        VStack(spacing: DayDreamTheme.Spacing.sm) {
            pageChrome
            CollaboratorPresenceBar(
                peers: environment.collaboration.peers,
                presenceByUser: environment.collaboration.presenceByUser,
                selfUserID: environment.auth.session?.user.id,
                currentPageID: documents.currentPageID?.rawValue
            )
            Spacer()
            DrawingToolbar(
                toolState: toolState,
                canUndo: canUndo,
                canRedo: canRedo,
                onUndo: { undoToken = UUID() },
                onRedo: { redoToken = UUID() }
            )
            .padding(.horizontal, DayDreamTheme.Spacing.md)
        }
        .padding(.top, DayDreamTheme.Spacing.sm)
        .padding(.bottom, DayDreamTheme.Spacing.md)
    }

    private var pageChrome: some View {
        HStack(alignment: .center, spacing: DayDreamTheme.Spacing.sm) {
            if let index = documents.currentPageIndex {
                Button {
                    showGoToPage = true
                } label: {
                    Text(pageStatusText(index: index))
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
                .buttonStyle(.plain)
                .padding(.leading, DayDreamTheme.Spacing.md)
                .accessibilityLabel("Go to page")
            }

            syncStatusChip

            Spacer(minLength: 0)

            PageStripView(
                pages: documents.pages,
                currentPageID: documents.currentPageID,
                previewImages: pagePreviewImages,
                onSelect: selectPage,
                onAdd: addPage,
                onDelete: requestDeletePage
            )
            .frame(maxWidth: 420)
            .padding(.trailing, DayDreamTheme.Spacing.md)
        }
    }

    private var editorBackdrop: some View {
        LinearGradient(
            colors: [
                DayDreamTheme.Colors.wash,
                DayDreamTheme.Colors.blush.opacity(0.55),
                DayDreamTheme.Colors.wash
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { documents.lastErrorMessage != nil },
            set: { if !$0 { documents.clearError() } }
        )
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                allowsFingerDrawing.toggle()
            } label: {
                Image(systemName: allowsFingerDrawing ? "hand.draw.fill" : "pencil.tip")
            }
            .accessibilityLabel(
                allowsFingerDrawing
                    ? "Finger drawing on"
                    : "Pencil only"
            )

            Button {
                resetZoomToken = UUID()
            } label: {
                Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
            }
            .accessibilityLabel("Reset zoom")

            Menu {
                Button {
                    showPDFImporter = true
                } label: {
                    Label("Import PDF", systemImage: "doc.richtext")
                }

                Button {
                    exportCurrentPage()
                } label: {
                    Label("Export Page PDF", systemImage: "square.and.arrow.up")
                }

                Divider()

                Button {
                    addPage()
                } label: {
                    Label("Add Page", systemImage: "doc.badge.plus")
                }

                Button {
                    showGoToPage = true
                } label: {
                    Label("Go to Page…", systemImage: "text.page")
                }
                .disabled(documents.pages.count <= 1)

                if let current = documents.currentPageID {
                    Button("Delete Current Page", role: .destructive) {
                        requestDeletePage(current)
                    }
                    .disabled(documents.pages.count <= 1)
                }

                Divider()

                Button {
                    toolState.usesVectorEraser = true
                    toolState.kind = .eraser
                } label: {
                    Label("Vector Eraser", systemImage: "eraser.line.dashed")
                }
                Button {
                    toolState.usesVectorEraser = false
                    toolState.kind = .eraser
                } label: {
                    Label("Bitmap Eraser", systemImage: "eraser")
                }
                Divider()
                Button("Clear Ink", role: .destructive) {
                    showClearConfirm = true
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("More tools")
        }
    }

    private func pageStatusText(index: Int) -> String {
        let base = "Page \(index + 1) of \(documents.pages.count)"
        if documents.currentPage?.isPDFPage == true {
            return base + " · PDF"
        }
        return base
    }

    @ViewBuilder
    private var syncStatusChip: some View {
        let sync = environment.sync
        let collab = environment.collaboration
        HStack(spacing: 8) {
            switch sync.status {
            case .idle:
                EmptyView()
            case .pending, .syncing, .offline, .error:
                Text(sync.statusLabel)
                    .font(DayDreamTypography.caption(11))
                    .foregroundStyle(DayDreamTheme.Colors.accent)
                    .lineLimit(1)
            }

            if collab.connectionState == .joined
                || collab.connectionState == .connecting
                || collab.connectionState == .error {
                Text(collab.statusLabel)
                    .font(DayDreamTypography.caption(11))
                    .foregroundStyle(DayDreamTheme.Colors.lavender)
                    .lineLimit(1)
            }
        }
    }

    private func openDocument() async {
        await documents.open(
            notebookID: NotebookID(notebookID),
            title: notebook?.title ?? "Untitled Notebook"
        )
        await loadPDFBackground()
        canvasAppeared = false
        withAnimation(DayDreamTheme.Motion.gentle) {
            canvasAppeared = true
        }
    }

    private var pagePreviewTaskKey: String {
        documents.pages
            .map { "\($0.id.rawValue.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.drawing.data.count)" }
            .joined(separator: "|")
    }

    private func loadPDFBackground() async {
        guard let page = documents.currentPage else {
            pdfBackgroundImage = nil
            return
        }
        pdfBackgroundImage = await documents.pdfBackgroundImage(for: page)
    }

    private func loadPagePreviews() async {
        var next: [UUID: UIImage] = [:]
        for page in documents.pages.prefix(24) {
            var pdfBackground: UIImage?
            if let source = page.pdfSource {
                pdfBackground = await documents.pdfBackgroundImage(for: page)
                _ = source
            }
            if let image = await ThumbnailCache.shared.preview(
                notebookID: notebookID,
                page: page,
                pdfBackground: pdfBackground
            ) {
                next[page.id.rawValue] = image
            }
        }
        pagePreviewImages = next
    }

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let name = url.lastPathComponent
            Task {
                await documents.importPDF(from: url, filename: name)
                await loadPDFBackground()
            }
        case .failure:
            documents.reportError("Couldn't open the selected PDF.")
        }
    }

    private func exportCurrentPage() {
        Task {
            if let url = await documents.exportCurrentPagePDF() {
                exportURL = url
                showExporter = true
            }
        }
    }

    private func selectPage(_ pageID: PageID) {
        Task {
            await documents.selectPage(pageID)
            canUndo = false
            canRedo = false
            await loadPDFBackground()
        }
    }

    private func addPage() {
        Task { await documents.addPage() }
    }

    private func requestDeletePage(_ pageID: PageID) {
        pagePendingDelete = pageID
        showDeletePageConfirm = true
    }

    private func deletePendingPage() {
        guard let pagePendingDelete else { return }
        Task {
            await documents.deletePage(pagePendingDelete)
            await loadPDFBackground()
        }
        self.pagePendingDelete = nil
    }

    private func clearCurrentPage() {
        Task {
            await documents.clearCurrentPageDrawing()
            clearToken = UUID()
            canUndo = false
            canRedo = false
        }
    }
}

/// UIKit share sheet bridge for exported PDFs.
struct ActivityView: UIViewControllerRepresentable {
    var activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    NavigationStack {
        NotebookEditorView(notebookID: UUID())
    }
    .environment(AppEnvironment())
}
