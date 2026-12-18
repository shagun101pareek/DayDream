import SwiftUI

/// Navigation destination for notebooks. PencilKit canvas ships on Day 3.
struct EditorPlaceholderView: View {
    let notebookID: UUID

    var body: some View {
        ZStack {
            BubblyBackground()

            SoftCard {
                VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                    Label("Editor Route Ready", systemImage: "pencil.tip")
                        .font(DayDreamTypography.headline())
                        .foregroundStyle(DayDreamTheme.Colors.ink)

                    Text("Notebook \(notebookID.uuidString.prefix(8))…")
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)

                    Text("The drawing engine, Apple Pencil input, zoom, and pan are scheduled for Day 3. This screen confirms navigation into a notebook context.")
                        .font(DayDreamTypography.body(15))
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
            }
            .padding(DayDreamTheme.Spacing.lg)
        }
        .navigationTitle("Notebook")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        EditorPlaceholderView(notebookID: UUID())
    }
}
