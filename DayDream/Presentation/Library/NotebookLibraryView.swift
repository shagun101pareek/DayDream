import SwiftUI

/// Day 1 home shell. Full notebook CRUD arrives on Day 2.
struct NotebookLibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var showDayOneToast = false

    var body: some View {
        ZStack {
            BubblyBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.lg) {
                    header
                    foundationCard
                    EmptyStateView(
                        title: "Ready when you are",
                        message: "Day 1 foundation is in place. Notebook creation and covers land on Day 2.",
                        systemImage: "sparkles",
                        actionTitle: "Preview Editor Route",
                        action: openSampleNotebook
                    )
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, DayDreamTheme.Spacing.lg)
                .padding(.vertical, DayDreamTheme.Spacing.md)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showDayOneToast = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(DayDreamTheme.Colors.accent)
                }
                .accessibilityLabel("Create notebook (coming Day 2)")
            }
        }
        .alert("Coming on Day 2", isPresented: $showDayOneToast) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Notebook creation, covers, folders, and renaming ship with the Day 2 library milestone.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
            Text("DayDream")
                .font(DayDreamTypography.brand(40))
                .foregroundStyle(DayDreamTheme.Colors.accent)
                .accessibilityAddTraits(.isHeader)

            Text("A cozy place for handwritten thoughts.")
                .font(DayDreamTypography.body())
                .foregroundStyle(DayDreamTheme.Colors.muted)
        }
        .padding(.top, DayDreamTheme.Spacing.sm)
    }

    private var foundationCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.sm) {
                Text("Day 1 Foundation")
                    .font(DayDreamTypography.headline())
                    .foregroundStyle(DayDreamTheme.Colors.ink)

                Text("Native SwiftUI shell, modular architecture, navigation, and a lavender cozy theme are live. Drawing arrives Day 3.")
                    .font(DayDreamTypography.body(15))
                    .foregroundStyle(DayDreamTheme.Colors.muted)
            }
        }
    }

    private func openSampleNotebook() {
        environment.router.navigate(to: .notebook(id: UUID()))
    }
}

#Preview {
    NavigationStack {
        NotebookLibraryView()
    }
    .environment(AppEnvironment())
}
