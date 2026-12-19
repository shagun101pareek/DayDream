import CoreGraphics
import Foundation
import PDFKit
import PencilKit
import UIKit

enum PDFSupportError: Error, LocalizedError {
    case unreadable
    case empty
    case pageMissing
    case exportFailed

    var errorDescription: String? {
        switch self {
        case .unreadable: "This PDF couldn't be opened."
        case .empty: "This PDF has no pages."
        case .pageMissing: "That PDF page is missing."
        case .exportFailed: "Couldn't export the annotated PDF."
        }
    }
}

enum PDFSupport {
    static let maxImportPages = 40
    static let targetPageWidth: CGFloat = 834

    static func pageCount(at url: URL) throws -> Int {
        guard let document = PDFDocument(url: url) else { throw PDFSupportError.unreadable }
        guard document.pageCount > 0 else { throw PDFSupportError.empty }
        return document.pageCount
    }

    static func pageSize(at url: URL, pageIndex: Int) throws -> PageSize {
        guard let document = PDFDocument(url: url),
              let page = document.page(at: pageIndex) else {
            throw PDFSupportError.pageMissing
        }
        let bounds = page.bounds(for: .mediaBox)
        let scale = targetPageWidth / max(bounds.width, 1)
        return PageSize(
            width: Double(targetPageWidth),
            height: Double(bounds.height * scale)
        )
    }

    @MainActor
    static func renderPageImage(
        at url: URL,
        pageIndex: Int,
        size: CGSize,
        scale: CGFloat? = nil
    ) throws -> UIImage {
        guard let document = PDFDocument(url: url),
              let page = document.page(at: pageIndex) else {
            throw PDFSupportError.pageMissing
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale ?? UIScreen.main.scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let media = page.bounds(for: .mediaBox)
            let scaleX = size.width / max(media.width, 1)
            let scaleY = size.height / max(media.height, 1)
            let drawScale = min(scaleX, scaleY)
            let drawSize = CGSize(width: media.width * drawScale, height: media.height * drawScale)
            let origin = CGPoint(
                x: (size.width - drawSize.width) * 0.5,
                y: (size.height - drawSize.height) * 0.5
            )

            context.cgContext.saveGState()
            context.cgContext.translateBy(x: origin.x, y: origin.y + drawSize.height)
            context.cgContext.scaleBy(x: drawScale, y: -drawScale)
            page.draw(with: .mediaBox, to: context.cgContext)
            context.cgContext.restoreGState()
        }
    }

    /// Flattens a PDF page + PencilKit overlay into a single-page PDF file.
    @MainActor
    static func exportAnnotatedPage(
        pdfURL: URL?,
        pdfPageIndex: Int?,
        pageSize: CGSize,
        drawing: PKDrawing,
        destinationURL: URL
    ) throws {
        let bounds = CGRect(origin: .zero, size: pageSize)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        try renderer.writePDF(to: destinationURL) { context in
            context.beginPage()
            let cg = context.cgContext

            UIColor.white.setFill()
            cg.fill(bounds)

            if let pdfURL,
               let pdfPageIndex,
               let document = PDFDocument(url: pdfURL),
               let page = document.page(at: pdfPageIndex) {
                let media = page.bounds(for: .mediaBox)
                let scaleX = pageSize.width / max(media.width, 1)
                let scaleY = pageSize.height / max(media.height, 1)
                let drawScale = min(scaleX, scaleY)
                let drawSize = CGSize(width: media.width * drawScale, height: media.height * drawScale)
                let origin = CGPoint(
                    x: (pageSize.width - drawSize.width) * 0.5,
                    y: (pageSize.height - drawSize.height) * 0.5
                )

                cg.saveGState()
                cg.translateBy(x: origin.x, y: origin.y + drawSize.height)
                cg.scaleBy(x: drawScale, y: -drawScale)
                page.draw(with: .mediaBox, to: cg)
                cg.restoreGState()
            }

            let image = drawing.image(from: bounds, scale: 2)
            image.draw(in: bounds)
        }
    }
}
