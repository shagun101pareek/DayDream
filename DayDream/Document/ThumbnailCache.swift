import Foundation
import PencilKit
import UIKit

/// Renders and caches low-res page previews for the library and page strip.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private var memory: [String: UIImage] = [:]
    private let fileManager = FileManager.default
    private let cacheDirectory: URL

    private init() {
        let support = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        cacheDirectory = support.appendingPathComponent("DayDreamThumbnails", isDirectory: true)
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func invalidate(notebookID: UUID) {
        let prefix = notebookID.uuidString.lowercased()
        memory = memory.filter { !$0.key.hasPrefix(prefix) }
        guard let files = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        for file in files where file.lastPathComponent.hasPrefix(prefix) {
            try? fileManager.removeItem(at: file)
        }
    }

    func preview(
        notebookID: UUID,
        page: PageDocument,
        pdfBackground: UIImage? = nil
    ) async -> UIImage? {
        let key = cacheKey(notebookID: notebookID, page: page)
        if let cached = memory[key] { return cached }

        let diskURL = cacheDirectory.appendingPathComponent("\(key).jpg")
        if let data = try? Data(contentsOf: diskURL),
           let image = UIImage(data: data) {
            memory[key] = image
            return image
        }

        let image = await Task.detached(priority: .utility) {
            Self.render(page: page, pdfBackground: pdfBackground)
        }.value

        guard let image else { return nil }
        memory[key] = image
        if let data = image.jpegData(compressionQuality: 0.72) {
            try? data.write(to: diskURL, options: .atomic)
        }
        return image
    }

    private func cacheKey(notebookID: UUID, page: PageDocument) -> String {
        let stamp = Int(page.updatedAt.timeIntervalSince1970 * 1000)
        let ink = page.drawing.data.count
        return "\(notebookID.uuidString.lowercased())-\(page.id.rawValue.uuidString.lowercased())-\(stamp)-\(ink)"
    }

    nonisolated private static func render(page: PageDocument, pdfBackground: UIImage?) -> UIImage? {
        let maxSide: CGFloat = 180
        let aspect = max(page.size.width / max(page.size.height, 1), 0.5)
        let width = aspect >= 1 ? maxSide : maxSide * aspect
        let height = aspect >= 1 ? maxSide / aspect : maxSide
        let size = CGSize(width: max(width, 40), height: max(height, 40))

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 2
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            if let pdfBackground {
                pdfBackground.draw(in: CGRect(origin: .zero, size: size))
            }

            guard !page.drawing.data.isEmpty,
                  let drawing = try? PKDrawing(data: page.drawing.data) else {
                return
            }

            let bounds = drawing.bounds
            guard bounds.width > 1, bounds.height > 1 else {
                let image = drawing.image(from: CGRect(origin: .zero, size: CGSize(width: page.size.width, height: page.size.height)), scale: 1)
                image.draw(in: CGRect(origin: .zero, size: size))
                return
            }

            let image = drawing.image(
                from: CGRect(origin: .zero, size: CGSize(width: page.size.width, height: page.size.height)),
                scale: 1
            )
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
