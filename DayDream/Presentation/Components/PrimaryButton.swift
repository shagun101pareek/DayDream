import SwiftUI

struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var action: () -> Void

    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DayDreamTheme.Spacing.sm) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .font(DayDreamTypography.headline(16))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, DayDreamTheme.Spacing.lg)
            .padding(.vertical, DayDreamTheme.Spacing.sm + 2)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                DayDreamTheme.Colors.accent,
                                DayDreamTheme.Colors.lavender
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: DayDreamTheme.Colors.shadow, radius: 10, x: 0, y: 6)
            )
            .scaleEffect(pressed ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(DayDreamTheme.Motion.gentle) { pressed = true }
                }
                .onEnded { _ in
                    withAnimation(DayDreamTheme.Motion.gentle) { pressed = false }
                }
        )
        .accessibilityLabel(title)
    }
}

#Preview {
    PrimaryButton(title: "New Notebook", systemImage: "plus") {}
        .padding()
        .background(DayDreamTheme.Colors.wash)
}
