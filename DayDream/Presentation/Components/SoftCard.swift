import SwiftUI

/// Rounded, soft surface used for interactive library items and panels.
struct SoftCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var padding: CGFloat = DayDreamTheme.Spacing.md
    @ViewBuilder var content: () -> Content

    @State private var appeared = false

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DayDreamTheme.Radius.bubble, style: .continuous)
                    .fill(colorScheme == .dark ? DayDreamTheme.Colors.darkBubble : DayDreamTheme.Colors.bubble)
                    .shadow(color: DayDreamTheme.Colors.shadow, radius: 18, x: 0, y: 8)
            )
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 8)
            .onAppear {
                guard !reduceMotion else {
                    appeared = true
                    return
                }
                withAnimation(DayDreamTheme.Motion.settle) {
                    appeared = true
                }
            }
    }
}

#Preview {
    SoftCard {
        Text("Cozy notebook")
            .font(DayDreamTypography.headline())
    }
    .padding()
    .background(DayDreamTheme.Colors.wash)
}
