import AVFoundation
import UIKit

@MainActor
final class ThumbnailStore {
    static let shared = ThumbnailStore()

    private let memory = NSCache<NSString, UIImage>()
    private let directory: URL
    private let fileManager = FileManager.default

    private init() {
        let docs = MediaItem.documentsURL
        directory = docs.appendingPathComponent(".thumbs", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        memory.countLimit = 80
    }

    func thumbnail(for item: MediaItem, maxPixel: CGFloat) async -> UIImage? {
        let key = item.path as NSString
        if let cached = memory.object(forKey: key) {
            return cached
        }

        let cacheURL = directory.appendingPathComponent(item.id.uuidString + ".jpg")
        if let data = try? Data(contentsOf: cacheURL), let image = UIImage(data: data) {
            memory.setObject(image, forKey: key)
            return image
        }

        guard let image = await render(item: item, maxPixel: maxPixel) else {
            return nil
        }
        memory.setObject(image, forKey: key)
        if let data = image.jpegData(compressionQuality: 0.82) {
            try? data.write(to: cacheURL, options: .atomic)
        }
        return image
    }

    private func render(item: MediaItem, maxPixel: CGFloat) async -> UIImage? {
        switch item.kind {
        case .photo:
            guard let data = try? Data(contentsOf: item.url) else { return nil }
            return Self.downsample(data: data, maxPixel: maxPixel)

        case .video:
            let asset = AVURLAsset(url: item.url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxPixel, height: maxPixel)
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
            let time = CMTime(seconds: 0.3, preferredTimescale: 600)
            do {
                let result = try await generator.image(at: time)
                return UIImage(cgImage: result.image)
            } catch {
                let fallback = CMTime(seconds: 0.0, preferredTimescale: 600)
                if let result = try? await generator.image(at: fallback) {
                    return UIImage(cgImage: result.image)
                }
                return nil
            }
        }
    }

    private static func downsample(data: Data, maxPixel: CGFloat) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
