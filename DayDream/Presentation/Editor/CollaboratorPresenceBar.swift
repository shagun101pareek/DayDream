import SwiftUI

/// Compact row of live collaborator identities (Day 11).
struct CollaboratorPresenceBar: View {
    var peers: [CollabPeer]
    var presenceByUser: [String: CollabPresence]
    var selfUserID: String?
    var currentPageID: UUID?

    private var others: [CollabPeer] {
        peers.filter { $0.userId != selfUserID }
    }

    var body: some View {
        if others.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(others) { peer in
                        presenceChip(for: peer)
                    }
                }
                .padding(.horizontal, DayDreamTheme.Spacing.md)
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private func presenceChip(for peer: CollabPeer) -> some View {
        let presence = presenceByUser[peer.userId]
        let onThisPage = presence?.pageId == currentPageID?.uuidString
        let initials = initials(from: peer.displayName)

        return HStack(spacing: 6) {
            Text(initials)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(DayDreamTheme.Colors.accent.opacity(onThisPage ? 1 : 0.55)))

            VStack(alignment: .leading, spacing: 0) {
                Text(peer.displayName)
                    .font(DayDreamTypography.caption(12))
                    .foregroundStyle(DayDreamTheme.Colors.ink)
                    .lineLimit(1)
                Text(onThisPage ? "On this page" : (presence?.pageId == nil ? "In notebook" : "Other page"))
                    .font(DayDreamTypography.caption(10))
                    .foregroundStyle(DayDreamTheme.Colors.muted)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(DayDreamTheme.Colors.wash.opacity(0.92))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DayDreamTheme.Colors.lavender.opacity(0.45), lineWidth: 1)
        )
    }

    private func initials(from name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let chars = parts.compactMap(\.first).map(String.init)
        return chars.isEmpty ? "?" : chars.joined().uppercased()
    }
}
