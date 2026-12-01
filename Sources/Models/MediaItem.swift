import Foundation

enum MediaKind: String, Codable, Hashable {
    case video
    case photo
}

struct MediaItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var path: String
    var kind: MediaKind
    var title: String
    var addedAt: Date = Date()
    var duration: Double?
    var pixelWidth: Int?
    var pixelHeight: Int?

    var url: URL {
        MediaItem.documentsURL.appendingPathComponent(path)
    }

    var displayTitle: String {
        title.isEmpty ? "未命名" : title
    }

    var durationText: String? {
        guard let duration, duration > 0, duration.isFinite else { return nil }
        let total = Int(duration.rounded())
        let minutes = total / 60
        let seconds = total % 60
        if minutes >= 60 {
            return String(format: "%d:%02d:%02d", minutes / 60, minutes % 60, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}
