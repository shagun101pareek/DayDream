import Foundation
import Observation
import PencilKit
import SwiftUI
import UIKit

enum DrawingToolKind: String, CaseIterable, Identifiable, Sendable {
    case pen
    case pencil
    case highlighter
    case eraser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pen: "Pen"
        case .pencil: "Pencil"
        case .highlighter: "Highlighter"
        case .eraser: "Eraser"
        }
    }

    var systemImage: String {
        switch self {
        case .pen: "pencil.tip"
        case .pencil: "pencil"
        case .highlighter: "highlighter"
        case .eraser: "eraser"
        }
    }
}

enum DrawingStrokeWidth: String, CaseIterable, Identifiable, Sendable {
    case fine
    case medium
    case bold

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fine: "Fine"
        case .medium: "Medium"
        case .bold: "Bold"
        }
    }

    func width(for kind: DrawingToolKind) -> CGFloat {
        switch (kind, self) {
        case (.pen, .fine): 2.5
        case (.pen, .medium): 4.5
        case (.pen, .bold): 8
        case (.pencil, .fine): 3
        case (.pencil, .medium): 6
        case (.pencil, .bold): 10
        case (.highlighter, .fine): 12
        case (.highlighter, .medium): 20
        case (.highlighter, .bold): 30
        case (.eraser, .fine): 8
        case (.eraser, .medium): 16
        case (.eraser, .bold): 28
        }
    }
}

enum DrawingInkColor: String, CaseIterable, Identifiable, Sendable {
    case ink
    case lavender
    case blush
    case plum
    case sky
    case mint
    case coral
    case charcoal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: "Ink"
        case .lavender: "Lavender"
        case .blush: "Blush"
        case .plum: "Plum"
        case .sky: "Sky"
        case .mint: "Mint"
        case .coral: "Coral"
        case .charcoal: "Charcoal"
        }
    }

    var color: Color {
        Color(uiColor: uiColor)
    }

    var uiColor: UIColor {
        switch self {
        case .ink:
            UIColor(red: 0.28, green: 0.24, blue: 0.38, alpha: 1)
        case .lavender:
            UIColor(red: 0.58, green: 0.48, blue: 0.78, alpha: 1)
        case .blush:
            UIColor(red: 0.86, green: 0.52, blue: 0.68, alpha: 1)
        case .plum:
            UIColor(red: 0.42, green: 0.30, blue: 0.56, alpha: 1)
        case .sky:
            UIColor(red: 0.42, green: 0.56, blue: 0.86, alpha: 1)
        case .mint:
            UIColor(red: 0.42, green: 0.70, blue: 0.62, alpha: 1)
        case .coral:
            UIColor(red: 0.90, green: 0.48, blue: 0.42, alpha: 1)
        case .charcoal:
            UIColor(red: 0.16, green: 0.16, blue: 0.20, alpha: 1)
        }
    }

    func uiColor(for kind: DrawingToolKind) -> UIColor {
        guard kind == .highlighter else { return uiColor }
        return uiColor.withAlphaComponent(0.45)
    }
}

@Observable
@MainActor
final class DrawingToolState {
    var kind: DrawingToolKind = .pen
    var color: DrawingInkColor = .ink
    var width: DrawingStrokeWidth = .medium
    var usesVectorEraser = true

    var showsColorControls: Bool {
        kind != .eraser
    }

    func makePKTool() -> PKTool {
        switch kind {
        case .pen:
            PKInkingTool(.pen, color: color.uiColor(for: .pen), width: width.width(for: .pen))
        case .pencil:
            PKInkingTool(.pencil, color: color.uiColor(for: .pencil), width: width.width(for: .pencil))
        case .highlighter:
            PKInkingTool(
                .marker,
                color: color.uiColor(for: .highlighter),
                width: width.width(for: .highlighter)
            )
        case .eraser:
            PKEraserTool(
                usesVectorEraser ? .vector : .bitmap,
                width: width.width(for: .eraser)
            )
        }
    }
}
