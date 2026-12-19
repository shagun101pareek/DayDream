import SwiftUI

struct CreateNotebookSheet: View {
    @Environment(\.dismiss) private var dismiss

    var initialFolderID: FolderID?
    var folders: [FolderSummary]
    var onCreate: (String, NotebookCoverStyle, FolderID?) -> Void

    @State private var title = ""
    @State private var coverStyle: NotebookCoverStyle = .lilac
    @State private var selectedFolderID: FolderID?
    @FocusState private var titleFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                DayDreamTheme.Colors.wash.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.lg) {
                        preview
                        titleField
                        coverPicker
                        if !folders.isEmpty {
                            folderPicker
                        }
                    }
                    .padding(DayDreamTheme.Spacing.lg)
                }
            }
            .navigationTitle("New Notebook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        onCreate(title, coverStyle, selectedFolderID)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                selectedFolderID = initialFolderID
                titleFocused = true
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var preview: some View {
        HStack {
            Spacer()
            NotebookCoverView(
                style: coverStyle,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "Untitled Notebook"
                    : title
            )
            .frame(width: 140)
            Spacer()
        }
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
            Text("Title")
                .font(DayDreamTypography.caption())
                .foregroundStyle(DayDreamTheme.Colors.muted)

            TextField("Untitled Notebook", text: $title)
                .font(DayDreamTypography.body())
                .padding(DayDreamTheme.Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                        .fill(DayDreamTheme.Colors.bubble)
                )
                .focused($titleFocused)
        }
    }

    private var coverPicker: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.sm) {
            Text("Cover")
                .font(DayDreamTypography.caption())
                .foregroundStyle(DayDreamTheme.Colors.muted)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 72), spacing: 12)],
                spacing: 12
            ) {
                ForEach(NotebookCoverStyle.allCases) { style in
                    Button {
                        coverStyle = style
                    } label: {
                        VStack(spacing: 6) {
                            NotebookCoverView(style: style, showsTitle: false)
                                .frame(height: 88)
                                .overlay {
                                    if coverStyle == style {
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(DayDreamTheme.Colors.accent, lineWidth: 3)
                                    }
                                }
                            Text(style.displayName)
                                .font(DayDreamTypography.caption(11))
                                .foregroundStyle(DayDreamTheme.Colors.muted)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var folderPicker: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
            Text("Folder")
                .font(DayDreamTypography.caption())
                .foregroundStyle(DayDreamTheme.Colors.muted)

            Picker("Folder", selection: $selectedFolderID) {
                Text("Unfiled").tag(FolderID?.none)
                ForEach(folders) { folder in
                    Text(folder.name).tag(Optional(folder.id))
                }
            }
            .pickerStyle(.menu)
            .padding(DayDreamTheme.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                    .fill(DayDreamTheme.Colors.bubble)
            )
        }
    }
}
