import SwiftUI

struct RenameItemSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialName: String
    var onSave: (String) -> Void

    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                DayDreamTheme.Colors.wash.ignoresSafeArea()

                TextField("Name", text: $name)
                    .font(DayDreamTypography.body())
                    .padding(DayDreamTheme.Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
                            .fill(DayDreamTheme.Colors.bubble)
                    )
                    .padding(DayDreamTheme.Spacing.lg)
                    .focused($nameFocused)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                name = initialName
                nameFocused = true
            }
        }
        .presentationDetents([.height(220)])
        .presentationDragIndicator(.visible)
    }
}
