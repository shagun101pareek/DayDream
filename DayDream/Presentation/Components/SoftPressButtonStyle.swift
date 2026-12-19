import SwiftUI

/// Gentle press scale for library cards and similar controls.
struct SoftPressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(
                DayDreamTheme.Motion.preferred(DayDreamTheme.Motion.snappy),
                value: configuration.isPressed
            )
    }
}
