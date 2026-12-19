import SwiftUI

/// Floating, canvas-first tool chrome — lavender / bubbly, not a dense ribbon.
struct DrawingToolbar: View {
    @Bindable var toolState: DrawingToolState
    var canUndo: Bool
    var canRedo: Bool
    var onUndo: () -> Void
    var onRedo: () -> Void

    var body: some View {
        VStack(spacing: DayDreamTheme.Spacing.sm) {
            if toolState.showsColorControls {
                colorRow
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: DayDreamTheme.Spacing.sm) {
                undoRedoCluster
                Divider()
                    .frame(height: 28)
                    .overlay(DayDreamTheme.Colors.lavender.opacity(0.35))
                toolCluster
                Divider()
                    .frame(height: 28)
                    .overlay(DayDreamTheme.Colors.lavender.opacity(0.35))
                widthCluster
            }
            .padding(.horizontal, DayDreamTheme.Spacing.md)
            .padding(.vertical, DayDreamTheme.Spacing.sm)
            .background(barBackground)
        }
        .animation(DayDreamTheme.Motion.gentle, value: toolState.kind)
        .animation(DayDreamTheme.Motion.gentle, value: toolState.color)
        .animation(DayDreamTheme.Motion.gentle, value: toolState.width)
    }

    private var barBackground: some View {
        RoundedRectangle(cornerRadius: DayDreamTheme.Radius.bubble, style: .continuous)
            .fill(DayDreamTheme.Colors.bubble)
            .shadow(color: DayDreamTheme.Colors.shadow, radius: 18, y: 8)
    }

    private var undoRedoCluster: some View {
        HStack(spacing: 4) {
            toolIconButton(
                systemImage: "arrow.uturn.backward",
                selected: false,
                enabled: canUndo,
                accessibilityLabel: "Undo",
                action: onUndo
            )
            toolIconButton(
                systemImage: "arrow.uturn.forward",
                selected: false,
                enabled: canRedo,
                accessibilityLabel: "Redo",
                action: onRedo
            )
        }
    }

    private var toolCluster: some View {
        HStack(spacing: 4) {
            ForEach(DrawingToolKind.allCases) { kind in
            toolIconButton(
                systemImage: kind.systemImage,
                selected: toolState.kind == kind,
                enabled: true,
                accessibilityLabel: kind.title
            ) {
                DayDreamHaptics.soft()
                toolState.kind = kind
            }
            }
        }
    }

    private var widthCluster: some View {
        HStack(spacing: 6) {
            ForEach(DrawingStrokeWidth.allCases) { width in
                Button {
                    DayDreamHaptics.soft()
                    toolState.width = width
                } label: {
                    Circle()
                        .fill(toolState.width == width ? DayDreamTheme.Colors.accent : DayDreamTheme.Colors.lavender.opacity(0.35))
                        .frame(width: widthDotSize(width), height: widthDotSize(width))
                        .frame(width: 28, height: 28)
                        .overlay {
                            if toolState.width == width {
                                Circle()
                                    .strokeBorder(DayDreamTheme.Colors.accent.opacity(0.35), lineWidth: 3)
                                    .frame(width: 28, height: 28)
                            }
                        }
                        .scaleEffect(toolState.width == width ? 1.06 : 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(width.title)
                .accessibilityAddTraits(toolState.width == width ? .isSelected : [])
            }
        }
    }

    private var colorRow: some View {
        HStack(spacing: 10) {
            ForEach(DrawingInkColor.allCases) { ink in
                Button {
                    DayDreamHaptics.soft()
                    toolState.color = ink
                    if toolState.kind == .eraser {
                        toolState.kind = .pen
                    }
                } label: {
                    Circle()
                        .fill(ink.color)
                        .frame(width: 26, height: 26)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    toolState.color == ink ? DayDreamTheme.Colors.ink : Color.white.opacity(0.65),
                                    lineWidth: toolState.color == ink ? 2.5 : 1
                                )
                        }
                        .shadow(color: DayDreamTheme.Colors.shadow, radius: 4, y: 2)
                        .scaleEffect(toolState.color == ink ? 1.08 : 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ink.title)
                .accessibilityAddTraits(toolState.color == ink ? .isSelected : [])
            }
        }
        .padding(.horizontal, DayDreamTheme.Spacing.md)
        .padding(.vertical, DayDreamTheme.Spacing.sm)
        .background(barBackground)
    }

    private func toolIconButton(
        systemImage: String,
        selected: Bool,
        enabled: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(selected ? Color.white : DayDreamTheme.Colors.ink)
                .frame(width: 36, height: 36)
                .background {
                    if selected {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [DayDreamTheme.Colors.accent, DayDreamTheme.Colors.lavender],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    } else {
                        Circle()
                            .fill(Color.clear)
                    }
                }
                .scaleEffect(selected ? 1.04 : 1)
                .opacity(enabled ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func widthDotSize(_ width: DrawingStrokeWidth) -> CGFloat {
        switch width {
        case .fine: 8
        case .medium: 12
        case .bold: 16
        }
    }
}

#Preview {
    ZStack {
        DayDreamTheme.Colors.wash.ignoresSafeArea()
        VStack {
            Spacer()
            DrawingToolbar(
                toolState: DrawingToolState(),
                canUndo: true,
                canRedo: false,
                onUndo: {},
                onRedo: {}
            )
            .padding()
        }
    }
}
