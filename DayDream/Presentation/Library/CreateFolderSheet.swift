import SwiftUI

struct CreateFolderSheet: View {
    @Environment(\.dismiss) private var dismiss

    var onCreate: (String) -> Void

    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                DayDreamTheme.Colors.wash.ignoresSafeArea()

                VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                    Text("Give this folder a cozy name.")
                        .font(DayDreamTypography.body())
                        .foregroundStyle(DayDreamTheme.Colors.muted)

                    TextField("New Folder", text: $name)
                        .font(DayDreamTypography.body())
                        .padding(DayDreamTheme.Spacing.md)
                        .background(
                            RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                                .fill(DayDreamTheme.Colors.bubble)
                        )
                        .focused($nameFocused)

                    Spacer()
                }
                .padding(DayDreamTheme.Spacing.lg)
            }
            .navigationTitle("New Folder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        onCreate(name)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { nameFocused = true }
        }
        .presentationDetents([.height(240)])
        .presentationDragIndicator(.visible)
    }
}
