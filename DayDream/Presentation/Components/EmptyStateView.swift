import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    var systemImage: String = "book.closed.fill"
    var actionTitle: String?
    var action: (() -> Void)?

    @State private var appear = false

    var body: some View {
        VStack(spacing: DayDreamTheme.Spacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .medium, design: .rounded))
                .foregroundStyle(DayDreamTheme.Colors.accent)
                .padding(DayDreamTheme.Spacing.lg)
                .background(
                    Circle()
                        .fill(DayDreamTheme.Colors.lavender.opacity(0.25))
                )
                .scaleEffect(appear ? 1 : 0.86)
                .opacity(appear ? 1 : 0)

            Text(title)
                .font(DayDreamTypography.title(24))
                .foregroundStyle(DayDreamTheme.Colors.ink)
                .multilineTextAlignment(.center)

            Text(message)
                .font(DayDreamTypography.body())
                .foregroundStyle(DayDreamTheme.Colors.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)

            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, systemImage: "plus", action: action)
                    .padding(.top, DayDreamTheme.Spacing.sm)
            }
        }
        .padding(DayDreamTheme.Spacing.xl)
        .onAppear {
            withAnimation(DayDreamTheme.Motion.gentle) {
                appear = true
            }
        }
    }
}

#Preview {
    EmptyStateView(
        title: "Your shelf is empty",
        message: "Create a notebook and start writing with Apple Pencil.",
        actionTitle: "New Notebook"
    ) {}
    .background(DayDreamTheme.Colors.wash)
}
