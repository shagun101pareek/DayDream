import SwiftUI

struct NotebookCoverView: View {
    let style: NotebookCoverStyle
    var title: String = ""
    var showsTitle: Bool = true

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(coverGradient)
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(.white.opacity(0.22))
                        .frame(width: 54, height: 54)
                        .offset(x: 10, y: -8)
                        .blur(radius: 1)
                }
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.35))
                        .frame(width: 6)
                        .padding(.vertical, 14)
                        .padding(.leading, 10)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                }

            if showsTitle {
                Text(title)
                    .font(DayDreamTypography.headline(15))
                    .foregroundStyle(style.titleColor)
                    .shadow(color: .black.opacity(style.usesDarkTitle ? 0.08 : 0.18), radius: 2, y: 1)
                    .lineLimit(2)
                    .padding(14)
            }
        }
        .aspectRatio(0.72, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var coverGradient: LinearGradient {
        LinearGradient(
            colors: style.gradientColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension NotebookCoverStyle {
    var gradientColors: [Color] {
        switch self {
        case .lilac:
            [Color(red: 0.78, green: 0.70, blue: 0.94), Color(red: 0.58, green: 0.48, blue: 0.78)]
        case .blush:
            [Color(red: 0.96, green: 0.82, blue: 0.90), Color(red: 0.82, green: 0.58, blue: 0.74)]
        case .mist:
            [Color(red: 0.88, green: 0.90, blue: 0.98), Color(red: 0.66, green: 0.70, blue: 0.90)]
        case .plum:
            [Color(red: 0.62, green: 0.48, blue: 0.78), Color(red: 0.38, green: 0.28, blue: 0.52)]
        case .sky:
            [Color(red: 0.78, green: 0.86, blue: 0.98), Color(red: 0.52, green: 0.62, blue: 0.88)]
        case .cream:
            [Color(red: 0.98, green: 0.94, blue: 0.88), Color(red: 0.90, green: 0.78, blue: 0.72)]
        }
    }

    var swatchColor: Color {
        gradientColors.last ?? DayDreamTheme.Colors.accent
    }

    var usesDarkTitle: Bool {
        self == .cream || self == .mist || self == .sky
    }

    var titleColor: Color {
        usesDarkTitle
            ? Color(red: 0.32, green: 0.28, blue: 0.42)
            : .white
    }
}

#Preview {
    HStack {
        ForEach(NotebookCoverStyle.allCases.prefix(3)) { style in
            NotebookCoverView(style: style, title: style.displayName)
                .frame(width: 110)
        }
    }
    .padding()
    .background(DayDreamTheme.Colors.wash)
}
