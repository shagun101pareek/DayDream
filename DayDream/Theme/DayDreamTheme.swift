import SwiftUI
import UIKit

/// Lavender, bubbly, cozy visual language for DayDream.
enum DayDreamTheme {
    enum Colors {
        /// Warm lavender wash
        static let wash = Color(red: 0.93, green: 0.90, blue: 0.98)
        /// Deeper cozy lavender
        static let lavender = Color(red: 0.72, green: 0.64, blue: 0.88)
        /// Primary accent for controls and brand moments
        static let accent = Color(red: 0.58, green: 0.48, blue: 0.78)
        /// Soft blush for highlights
        static let blush = Color(red: 0.95, green: 0.88, blue: 0.94)
        /// Ink for body text (adapts to light / dark)
        static let ink = Color(light: Color(red: 0.28, green: 0.24, blue: 0.38),
                               dark: Color(red: 0.94, green: 0.92, blue: 0.98))
        /// Muted secondary text
        static let muted = Color(light: Color(red: 0.52, green: 0.46, blue: 0.62),
                                 dark: Color(red: 0.72, green: 0.68, blue: 0.82))
        /// Bubble / surface fill
        static let bubble = Color.white.opacity(0.72)
        /// Soft shadow tint
        static let shadow = Color(red: 0.58, green: 0.48, blue: 0.78).opacity(0.18)

        static let darkWash = Color(red: 0.14, green: 0.12, blue: 0.20)
        static let darkBubble = Color(red: 0.22, green: 0.19, blue: 0.30).opacity(0.92)
        static let darkInk = Color(red: 0.94, green: 0.92, blue: 0.98)
    }

    enum Spacing {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
    }

    enum Radius {
        static let bubble: CGFloat = 22
        static let soft: CGFloat = 16
        static let pill: CGFloat = 999
    }

    enum Motion {
        static let gentle = Animation.spring(response: 0.45, dampingFraction: 0.78)
        static let softFade = Animation.easeInOut(duration: 0.35)
        static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.82)
        static let settle = Animation.spring(response: 0.55, dampingFraction: 0.86)

        /// Prefer reduced motion when the user has enabled it system-wide.
        static func preferred(_ animation: Animation) -> Animation? {
            UIAccessibility.isReduceMotionEnabled ? nil : animation
        }
    }
}

enum DayDreamHaptics {
    static func soft() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
        #endif
    }

    static func light() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    static func success() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
