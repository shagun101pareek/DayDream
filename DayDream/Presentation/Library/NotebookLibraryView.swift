import SwiftUI

struct NotebookLibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showCreateNotebook = false
    @State private var showCreateFolder = false
    @State private var notebookPendingRename: NotebookSummary?
    @State private var folderPendingRename: FolderSummary?
    @State private var notebookPendingMove: NotebookSummary?
    @State private var appearGrid = false
    @State private var searchText = ""

    private var store: NotebookLibraryStore { environment.library }

    private let columns = [
        GridItem(.adaptive(minimum: 140, maximum: 200), spacing: DayDreamTheme.Spacing.md)
    ]

    var body: some View {
        ZStack {
            BubblyBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.lg) {
                    header
                    searchAndSort
                    folderChips
                    if store.isSearching {
                        searchResults
                    }
                    content
                }
                .padding(.horizontal, DayDreamTheme.Spacing.lg)
                .padding(.vertical, DayDreamTheme.Spacing.md)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .task { await store.load() }
        .onChange(of: searchText) { _, newValue in
            store.searchQuery = newValue
            Task { await store.refreshSearchIfNeeded() }
        }
        .sheet(isPresented: $showCreateNotebook) {
            CreateNotebookSheet(
                initialFolderID: store.browseScopeFolderIDForCreate(),
                folders: store.sortedFolders
            ) { title, cover, folderID in
                Task {
                    if let created = await store.createNotebook(
                        title: title,
                        coverStyle: cover,
                        folderID: folderID
                    ) {
                        environment.router.navigate(to: .notebook(id: created.id.rawValue))
                    }
                }
            }
        }
        .sheet(isPresented: $showCreateFolder) {
            CreateFolderSheet { name in
                Task { await store.createFolder(name: name) }
            }
        }
        .sheet(item: $notebookPendingRename) { notebook in
            RenameItemSheet(title: "Rename Notebook", initialName: notebook.title) { name in
                Task { await store.renameNotebook(id: notebook.id, title: name) }
            }
        }
        .sheet(item: $folderPendingRename) { folder in
            RenameItemSheet(title: "Rename Folder", initialName: folder.name) { name in
                Task { await store.renameFolder(id: folder.id, name: name) }
            }
        }
        .confirmationDialog(
            "Move to Folder",
            isPresented: Binding(
                get: { notebookPendingMove != nil },
                set: { if !$0 { notebookPendingMove = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Unfiled") {
                guard let notebook = notebookPendingMove else { return }
                Task { await store.moveNotebook(id: notebook.id, to: nil) }
                notebookPendingMove = nil
            }
            ForEach(store.sortedFolders) { folder in
                Button(folder.name) {
                    guard let notebook = notebookPendingMove else { return }
                    Task { await store.moveNotebook(id: notebook.id, to: folder.id) }
                    notebookPendingMove = nil
                }
            }
            Button("Cancel", role: .cancel) {
                notebookPendingMove = nil
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { store.lastErrorMessage != nil },
                set: { if !$0 { store.clearError() } }
            )
        ) {
            Button("OK", role: .cancel) { store.clearError() }
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
            Text("DayDream")
                .font(DayDreamTypography.brand(40))
                .foregroundStyle(DayDreamTheme.Colors.accent)
                .accessibilityAddTraits(.isHeader)

            Text(store.scopeTitle)
                .font(DayDreamTypography.body())
                .foregroundStyle(DayDreamTheme.Colors.muted)
        }
        .padding(.top, DayDreamTheme.Spacing.sm)
    }

    private var searchAndSort: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.sm) {
            HStack(spacing: DayDreamTheme.Spacing.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DayDreamTheme.Colors.muted)
                TextField("Search notebooks, folders, pages", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        store.clearSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DayDreamTheme.Colors.muted)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                    .fill(DayDreamTheme.Colors.bubble.opacity(0.9))
            )

            Menu {
                ForEach(LibrarySort.allCases) { option in
                    Button {
                        store.sort = option
                    } label: {
                        if store.sort == option {
                            Label(option.label, systemImage: "checkmark")
                        } else {
                            Text(option.label)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(store.sort.label)
                        .lineLimit(1)
                }
                .font(DayDreamTypography.caption(13))
                .foregroundStyle(DayDreamTheme.Colors.accent)
            }
        }
    }

    private var folderChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DayDreamTheme.Spacing.sm) {
                scopeChip(title: "All", selected: store.browseScope == .all) {
                    store.browseScope = .all
                }
                scopeChip(title: "Favorites", selected: store.browseScope == .favorites, systemImage: "heart.fill") {
                    store.browseScope = .favorites
                }
                scopeChip(title: "Unfiled", selected: store.browseScope == .unfiled) {
                    store.browseScope = .unfiled
                }
                ForEach(store.sortedFolders) { folder in
                    scopeChip(
                        title: folder.name,
                        selected: store.browseScope == .folder(folder.id),
                        systemImage: "folder.fill"
                    ) {
                        store.browseScope = .folder(folder.id)
                    }
                    .contextMenu {
                        Button("Rename") { folderPendingRename = folder }
                        Button("Delete Folder", role: .destructive) {
                            Task { await store.deleteFolder(id: folder.id) }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        let hits = store.searchHits
        if hits.isEmpty {
            Text("No matches for “\(store.searchQuery)”")
                .font(DayDreamTypography.caption())
                .foregroundStyle(DayDreamTheme.Colors.muted)
        } else {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.sm) {
                Text("Matches")
                    .font(DayDreamTypography.headline(14))
                    .foregroundStyle(DayDreamTheme.Colors.ink)

                ForEach(hits.prefix(12)) { hit in
                    Button {
                        handleSearchHit(hit)
                    } label: {
                        HStack(spacing: DayDreamTheme.Spacing.sm) {
                            Image(systemName: hitIcon(hit.kind))
                                .foregroundStyle(DayDreamTheme.Colors.accent)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(hit.title)
                                    .font(DayDreamTypography.headline(14))
                                    .foregroundStyle(DayDreamTheme.Colors.ink)
                                Text(hit.subtitle)
                                    .font(DayDreamTypography.caption(12))
                                    .foregroundStyle(DayDreamTheme.Colors.muted)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(DayDreamTheme.Colors.bubble.opacity(0.85))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if store.isLoading && store.notebooks.isEmpty {
            ProgressView()
                .tint(DayDreamTheme.Colors.accent)
                .frame(maxWidth: .infinity)
                .padding(.top, DayDreamTheme.Spacing.xl)
        } else if store.visibleNotebooks.isEmpty {
            EmptyStateView(
                title: emptyTitle,
                message: emptyMessage,
                systemImage: store.browseScope == .favorites ? "heart" : "book.closed.fill",
                actionTitle: store.browseScope == .favorites ? nil : "New Notebook",
                action: store.browseScope == .favorites ? nil : { showCreateNotebook = true }
            )
            .frame(maxWidth: .infinity)
            .padding(.top, DayDreamTheme.Spacing.md)
        } else {
            LazyVGrid(columns: columns, spacing: DayDreamTheme.Spacing.lg) {
                ForEach(Array(store.visibleNotebooks.enumerated()), id: \.element.id) { index, notebook in
                    NotebookCardView(
                        notebook: notebook,
                        pageCount: store.pageStats[notebook.id.rawValue]?.pageCount,
                        isFavorite: store.isFavorite(notebook.id)
                    ) {
                        environment.router.navigate(to: .notebook(id: notebook.id.rawValue))
                    }
                    .contextMenu { notebookContextMenu(for: notebook) }
                    .opacity(appearGrid ? 1 : 0)
                    .offset(y: appearGrid ? 0 : 12)
                    .animation(
                        DayDreamTheme.Motion.gentle.delay(Double(index) * 0.04),
                        value: appearGrid
                    )
                }
            }
            .onAppear { appearGrid = true }
            .onChange(of: store.browseScope) { _, _ in
                appearGrid = false
                withAnimation(DayDreamTheme.Motion.gentle) { appearGrid = true }
            }
            .onChange(of: store.sort) { _, _ in
                appearGrid = false
                withAnimation(DayDreamTheme.Motion.gentle) { appearGrid = true }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Button("New Notebook", systemImage: "book.closed") {
                    showCreateNotebook = true
                }
                Button("New Folder", systemImage: "folder.badge.plus") {
                    showCreateFolder = true
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(DayDreamTheme.Colors.accent)
            }
            .accessibilityLabel("Create")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showCreateNotebook = true
            } label: {
                Text("New")
                    .font(DayDreamTypography.headline(15))
                    .foregroundStyle(DayDreamTheme.Colors.accent)
            }
        }
    }

    @ViewBuilder
    private func notebookContextMenu(for notebook: NotebookSummary) -> some View {
        Button(store.isFavorite(notebook.id) ? "Remove Favorite" : "Favorite", systemImage: store.isFavorite(notebook.id) ? "heart.slash" : "heart") {
            store.toggleFavorite(notebook.id)
        }
        Button("Rename", systemImage: "pencil") {
            notebookPendingRename = notebook
        }
        Button("Duplicate", systemImage: "plus.square.on.square") {
            Task { await store.duplicateNotebook(id: notebook.id) }
        }
        Button("Move to Folder…", systemImage: "folder") {
            notebookPendingMove = notebook
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) {
            Task { await store.deleteNotebook(id: notebook.id) }
        }
    }

    private func handleSearchHit(_ hit: LibrarySearchHit) {
        switch hit.kind {
        case .notebook:
            if let id = hit.notebookID {
                environment.router.navigate(to: .notebook(id: id))
            }
        case .page:
            if let id = hit.notebookID {
                environment.router.navigate(to: .notebook(id: id))
            }
        case .folder:
            if let folderID = hit.folderID {
                store.browseScope = .folder(FolderID(folderID))
                searchText = ""
                store.clearSearch()
            }
        }
    }

    private func hitIcon(_ kind: LibrarySearchHit.Kind) -> String {
        switch kind {
        case .notebook: "book.closed.fill"
        case .folder: "folder.fill"
        case .page: "doc.text"
        }
    }

    private func scopeChip(
        title: String,
        selected: Bool,
        systemImage: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption)
                }
                Text(title)
                    .font(DayDreamTypography.caption(13))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? DayDreamTheme.Colors.accent : DayDreamTheme.Colors.bubble)
            )
            .foregroundStyle(selected ? Color.white : DayDreamTheme.Colors.ink)
        }
        .buttonStyle(.plain)
    }

    private var emptyTitle: String {
        if store.isSearching { return "No notebooks match" }
        switch store.browseScope {
        case .all:
            return "Your shelf is empty"
        case .unfiled:
            return "Nothing unfiled"
        case .favorites:
            return "No favorites yet"
        case .folder:
            return "This folder is empty"
        }
    }

    private var emptyMessage: String {
        if store.isSearching {
            return "Try another title, or clear search to browse everything."
        }
        switch store.browseScope {
        case .all:
            return "Create a notebook, pick a cover, and start writing."
        case .unfiled:
            return "Notebooks without a folder will show up here."
        case .favorites:
            return "Long-press a notebook and choose Favorite."
        case .folder:
            return "Add a notebook to this folder or move one from All."
        }
    }
}

#Preview {
    NavigationStack {
        NotebookLibraryView()
    }
    .environment(AppEnvironment())
}
