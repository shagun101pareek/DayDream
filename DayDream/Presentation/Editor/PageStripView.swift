import SwiftUI

struct PageStripView: View {
    let pages: [PageDocument]
    let currentPageID: PageID?
    var previewImages: [UUID: UIImage] = [:]
    var onSelect: (PageID) -> Void
    var onAdd: () -> Void
    var onDelete: (PageID) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DayDreamTheme.Spacing.sm) {
                    ForEach(pages) { page in
                        pageThumb(page)
                            .id(page.id.rawValue)
                            .contextMenu {
                                Button("Delete Page", role: .destructive) {
                                    onDelete(page.id)
                                }
                                .disabled(pages.count <= 1)
                            }
                    }

                    Button(action: onAdd) {
                        VStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                            Text("Page")
                                .font(DayDreamTypography.caption(11))
                        }
                        .foregroundStyle(DayDreamTheme.Colors.accent)
                        .frame(width: 54, height: 72)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    DayDreamTheme.Colors.accent.opacity(0.45),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                                )
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(DayDreamTheme.Colors.bubble.opacity(0.7))
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add page")
                }
                .padding(.horizontal, DayDreamTheme.Spacing.md)
                .padding(.vertical, 6)
            }
            .onChange(of: currentPageID?.rawValue) { _, newValue in
                guard let newValue else { return }
                withAnimation(DayDreamTheme.Motion.softFade) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                .fill(DayDreamTheme.Colors.bubble.opacity(0.92))
                .shadow(color: DayDreamTheme.Colors.shadow, radius: 10, y: 4)
        )
    }

    private func pageThumb(_ page: PageDocument) -> some View {
        let selected = page.id == currentPageID
        let preview = previewImages[page.id.rawValue]
        return Button {
            onSelect(page.id)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white)

                    if let preview {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFill()
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .padding(2)
                    } else if page.isPDFPage {
                        Image(systemName: "doc.richtext")
                            .font(.caption2)
                            .foregroundStyle(DayDreamTheme.Colors.accent)
                    } else if !page.drawing.isEmpty {
                        Image(systemName: "scribble.variable")
                            .font(.caption)
                            .foregroundStyle(DayDreamTheme.Colors.lavender)
                    }

                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            selected ? DayDreamTheme.Colors.accent : DayDreamTheme.Colors.lavender.opacity(0.35),
                            lineWidth: selected ? 2.5 : 1
                        )
                }
                .frame(width: 44, height: 58)
                .shadow(color: DayDreamTheme.Colors.shadow.opacity(selected ? 1 : 0.4), radius: 6, y: 3)

                Text("\(page.index + 1)")
                    .font(DayDreamTypography.caption(11))
                    .foregroundStyle(selected ? DayDreamTheme.Colors.accent : DayDreamTheme.Colors.muted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Page \(page.index + 1)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    PageStripView(
        pages: [
            PageDocument.blank(index: 0),
            PageDocument.blank(index: 1)
        ],
        currentPageID: nil,
        onSelect: { _ in },
        onAdd: {},
        onDelete: { _ in }
    )
    .padding()
    .background(DayDreamTheme.Colors.wash)
}
