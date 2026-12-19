import SwiftUI

struct NotebookCardView: View {
    @Environment(AppEnvironment.self) private var environment

    let notebook: NotebookSummary
    var pageCount: Int?
    var isFavorite: Bool
    var onOpen: () -> Void

    @State private var previewImage: UIImage?

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.sm) {
                ZStack(alignment: .topTrailing) {
                    cover
                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption)
                            .foregroundStyle(Color(red: 0.86, green: 0.45, blue: 0.62))
                            .padding(8)
                            .background(Circle().fill(.white.opacity(0.85)))
                            .padding(6)
                    }
                }
                .shadow(color: DayDreamTheme.Colors.shadow, radius: 12, y: 8)

                Text(notebook.title)
                    .font(DayDreamTypography.headline(15))
                    .foregroundStyle(DayDreamTheme.Colors.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    if let pageCount {
                        Text("\(pageCount) page\(pageCount == 1 ? "" : "s")")
                            .font(DayDreamTypography.caption(12))
                            .foregroundStyle(DayDreamTheme.Colors.muted)
                    }
                    Spacer(minLength: 0)
                    Text(notebook.updatedAt, style: .relative)
                        .font(DayDreamTypography.caption(12))
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftPressButtonStyle())
        .task(id: "\(notebook.id.rawValue)-\(notebook.updatedAt.timeIntervalSince1970)") {
            await loadPreview()
        }
        .accessibilityLabel("Notebook \(notebook.title)")
        .accessibilityHint("Opens the notebook")
    }

    @ViewBuilder
    private var cover: some View {
        if let previewImage {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .aspectRatio(0.72, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.4)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .overlay(alignment: .bottomLeading) {
                    Text(notebook.title)
                        .font(DayDreamTypography.headline(13))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .padding(12)
                }
        } else {
            NotebookCoverView(style: notebook.coverStyle, title: notebook.title)
        }
    }

    private func loadPreview() async {
        let persistence = environment.persistence
        guard let page = try? await persistence.firstPage(notebookID: notebook.id) else {
            previewImage = nil
            return
        }
        // Prefer ink/PDF preview; fall back to styled cover when page is blank.
        if page.drawing.isEmpty && page.pdfSource == nil {
            previewImage = nil
            return
        }

        var pdfBackground: UIImage?
        if let source = page.pdfSource,
           let url = try? await persistence.pdfFileURL(for: source.assetID) {
            pdfBackground = try? PDFSupport.renderPageImage(
                at: url,
                pageIndex: source.pageIndex,
                size: CGSize(width: 180, height: 240)
            )
        }
        previewImage = await ThumbnailCache.shared.preview(
            notebookID: notebook.id.rawValue,
            page: page,
            pdfBackground: pdfBackground
        )
    }
}

#Preview {
    NotebookCardView(
        notebook: NotebookSummary(title: "Morning pages", coverStyle: .blush),
        pageCount: 3,
        isFavorite: true,
        onOpen: {}
    )
    .environment(AppEnvironment())
    .frame(width: 160)
    .padding()
    .background(DayDreamTheme.Colors.wash)
}
