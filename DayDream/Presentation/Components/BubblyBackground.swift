import SwiftUI
import UIKit

/// Soft lavender atmosphere with gentle floating bubbles.
struct BubblyBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var breathe = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [DayDreamTheme.Colors.darkWash, Color(red: 0.18, green: 0.14, blue: 0.28)]
                    : [DayDreamTheme.Colors.wash, DayDreamTheme.Colors.blush, DayDreamTheme.Colors.wash],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                Circle()
                    .fill(DayDreamTheme.Colors.lavender.opacity(colorScheme == .dark ? 0.18 : 0.28))
                    .frame(width: geo.size.width * 0.55)
                    .blur(radius: 40)
                    .offset(
                        x: breathe ? geo.size.width * 0.35 : geo.size.width * 0.45,
                        y: breathe ? -40 : -10
                    )

                Circle()
                    .fill(DayDreamTheme.Colors.blush.opacity(colorScheme == .dark ? 0.12 : 0.45))
                    .frame(width: geo.size.width * 0.4)
                    .blur(radius: 36)
                    .offset(
                        x: breathe ? -30 : -10,
                        y: breathe ? geo.size.height * 0.55 : geo.size.height * 0.62
                    )

                Circle()
                    .fill(DayDreamTheme.Colors.accent.opacity(0.12))
                    .frame(width: 120)
                    .blur(radius: 20)
                    .offset(
                        x: geo.size.width * 0.7,
                        y: breathe ? geo.size.height * 0.3 : geo.size.height * 0.35
                    )
            }
            .ignoresSafeArea()
        }
        .onAppear {
            guard !UIAccessibility.isReduceMotionEnabled else { return }
            withAnimation(.easeInOut(duration: 5.5).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}

#Preview {
    BubblyBackground()
}
