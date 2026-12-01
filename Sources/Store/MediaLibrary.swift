import AVFoundation
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct VideoTransfer: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: received.file, to: destination)
            return VideoTransfer(url: destination)
        }
    }
}

enum ImportError: LocalizedError {
    case unreadable

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return "无法读取这个文件，可能是格式不支持。"
        }
    }
}

@MainActor
final class MediaLibrary: ObservableObject {
    @Published private(set) var items: [MediaItem] = []
    @Published var isWorking = false
    @Published var statusText = ""
    @Published var errorMessage: String?

    let mediaDirectory: URL
    private let indexURL: URL
    private let fileManager = FileManager.default

    init() {
        let docs = MediaItem.documentsURL
        mediaDirectory = docs.appendingPathComponent("Media", isDirectory: true)
        indexURL = docs.appendingPathComponent("library.json")
        try? fileManager.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
        loadIndex()
        rescan()
    }

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([MediaItem].self, from: data)
        else {
            return
        }
        items = decoded
    }

    private func saveIndex() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(items) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    func rescan() {
        adoptLooseFiles()
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .isRegularFileKey]
        let files = (try? fileManager.contentsOfDirectory(
            at: mediaDirectory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []

        var existingPaths = Set<String>()
        var knownPaths = Set(items.map { $0.path })
        var discovered: [MediaItem] = []

        for file in files {
            let relative = "Media/" + file.lastPathComponent
            existingPaths.insert(relative)
            guard !knownPaths.contains(relative) else { continue }
            let isFile = (try? file.resourceValues(forKeys: keys))?.isRegularFile ?? true
            guard isFile else { continue }
            if let item = makeItem(for: file) {
                discovered.append(item)
                knownPaths.insert(relative)
            }
        }

        let kept = items.filter { existingPaths.contains($0.path) }
        items = (discovered + kept).sorted { $0.addedAt > $1.addedAt }
        saveIndex()

        if discovered.contains(where: { $0.kind == .video }) {
            loadDurations()
        }
    }

    private func adoptLooseFiles() {
        let docs = MediaItem.documentsURL
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let entries = try? fileManager.contentsOfDirectory(
            at: docs,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for url in entries {
            guard (try? url.resourceValues(forKeys: keys))?.isRegularFile ?? false else { continue }
            let ext = url.pathExtension.lowercased()
            guard let type = UTType(filenameExtension: ext),
                  type.conforms(to: .movie) || type.conforms(to: .image)
            else {
                continue
            }
            let destination = mediaDirectory.appendingPathComponent(url.lastPathComponent)
            if fileManager.fileExists(atPath: destination.path) { continue }
            try? fileManager.moveItem(at: url, to: destination)
        }
    }

    private func makeItem(for url: URL) -> MediaItem? {
        let ext = url.pathExtension.lowercased()
        guard let type = UTType(filenameExtension: ext) else { return nil }

        let kind: MediaKind
        if type.conforms(to: .movie) || type.conforms(to: .video) {
            kind = .video
        } else if type.conforms(to: .image) {
            kind = .photo
        } else {
            return nil
        }

        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        let title = url.deletingPathExtension().lastPathComponent
        return MediaItem(
            path: "Media/" + url.lastPathComponent,
            kind: kind,
            title: title,
            addedAt: modified ?? Date()
        )
    }

    private func loadDurations() {
        let snapshot = items
        Task {
            var changed = false
            for item in snapshot where item.kind == .video && item.duration == nil {
                let asset = AVURLAsset(url: item.url)
                guard let duration = try? await asset.load(.duration) else { continue }
                let seconds = CMTimeGetSeconds(duration)
                guard seconds.isFinite, seconds > 0 else { continue }
                if let index = items.firstIndex(where: { $0.id == item.id }) {
                    items[index].duration = seconds
                    changed = true
                }
            }
            if changed { saveIndex() }
        }
    }

    func importPhotos(_ selections: [PhotosPickerItem]) async {
        guard !selections.isEmpty else { return }
        isWorking = true
        defer {
            isWorking = false
            statusText = ""
        }

        for (index, selection) in selections.enumerated() {
            statusText = "正在导入 \(index + 1) / \(selections.count)"
            do {
                try await importOne(selection)
            } catch {
                errorMessage = "第 \(index + 1) 个文件导入失败：\(error.localizedDescription)"
            }
        }
        rescan()
    }

    private func importOne(_ selection: PhotosPickerItem) async throws {
        let isMovie = selection.supportedContentTypes.contains { $0.conforms(to: .movie) }

        if isMovie {
            guard let transfer = try await selection.loadTransferable(type: VideoTransfer.self) else {
                throw ImportError.unreadable
            }
            defer { try? fileManager.removeItem(at: transfer.url) }
            try adopt(from: transfer.url, extensionHint: transfer.url.pathExtension)
            return
        }

        guard let data = try await selection.loadTransferable(type: Data.self) else {
            throw ImportError.unreadable
        }
        let ext = selection.supportedContentTypes
            .first(where: { $0.conforms(to: .image) })?
            .preferredFilenameExtension ?? "jpg"
        let temp = fileManager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
        try data.write(to: temp, options: .atomic)
        defer { try? fileManager.removeItem(at: temp) }
        try adopt(from: temp, extensionHint: ext)
    }

    func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        isWorking = true
        Task {
            var failures: [String] = []
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                do {
                    try adopt(from: url, extensionHint: url.pathExtension)
                } catch {
                    failures.append("\(url.lastPathComponent)：\(error.localizedDescription)")
                }
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            if !failures.isEmpty {
                errorMessage = failures.joined(separator: "\n")
            }
            rescan()
            isWorking = false
            statusText = ""
        }
    }

    private func adopt(from source: URL, extensionHint: String) throws {
        var ext = extensionHint.lowercased()
        if ext.isEmpty {
            ext = source.pathExtension.lowercased()
        }
        if ext.isEmpty || UTType(filenameExtension: ext) == nil {
            ext = "dat"
        }
        let destination = mediaDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
        try fileManager.copyItem(at: source, to: destination)
    }

    func delete(_ item: MediaItem) {
        try? fileManager.removeItem(at: item.url)
        let thumbs = MediaItem.documentsURL
            .appendingPathComponent(".thumbs", isDirectory: true)
            .appendingPathComponent(item.id.uuidString + ".jpg")
        try? fileManager.removeItem(at: thumbs)
        items.removeAll { $0.id == item.id }
        saveIndex()
    }
}
