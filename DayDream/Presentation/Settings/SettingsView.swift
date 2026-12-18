import SwiftUI

struct SettingsView: View {
    var body: some View {
        ZStack {
            BubblyBackground()

            ScrollView {
                VStack(spacing: DayDreamTheme.Spacing.md) {
                    SoftCard {
                        settingsRow(
                            title: "Appearance",
                            detail: "Lavender · bubbly · cozy",
                            systemImage: "paintpalette.fill"
                        )
                    }

                    SoftCard {
                        settingsRow(
                            title: "Platforms",
                            detail: "iPad primary · iPhone adapted · Mac later",
                            systemImage: "ipad.and.iphone"
                        )
                    }

                    SoftCard {
                        settingsRow(
                            title: "Build",
                            detail: "Day 1 — Project Foundation",
                            systemImage: "hammer.fill"
                        )
                    }

                    SoftCard {
                        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
                            Text("About DayDream")
                                .font(DayDreamTypography.headline())
                                .foregroundStyle(DayDreamTheme.Colors.ink)
                            Text("A native digital notebook for Apple Pencil handwriting, organization, and collaboration.")
                                .font(DayDreamTypography.body(15))
                                .foregroundStyle(DayDreamTheme.Colors.muted)
                        }
                    }
                }
                .padding(DayDreamTheme.Spacing.lg)
            }
        }
        .navigationTitle("Settings")
    }

    private func settingsRow(title: String, detail: String, systemImage: String) -> some View {
        HStack(spacing: DayDreamTheme.Spacing.md) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(DayDreamTheme.Colors.accent)
                .frame(width: 36, height: 36)
                .background(Circle().fill(DayDreamTheme.Colors.lavender.opacity(0.28)))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DayDreamTypography.headline(16))
                    .foregroundStyle(DayDreamTheme.Colors.ink)
                Text(detail)
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.muted)
            }
            Spacer(minLength: 0)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
