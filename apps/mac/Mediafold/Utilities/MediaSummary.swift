import Foundation

enum MediaSummary {
    static func text(photoCount: Int, videoCount: Int, mediaCount: Int) -> String {
        var parts: [String] = []
        if photoCount > 0 {
            parts.append(L("\(photoCount) photos"))
        }
        if videoCount > 0 {
            parts.append(L("\(videoCount) videos"))
        }
        if parts.isEmpty {
            return L("\(mediaCount) items")
        }
        return parts.joined(separator: ", ")
    }

    static func text(for items: [MediaItem]) -> String {
        let videoCount = items.filter(\.isVideo).count
        let photoCount = items.count - videoCount
        return text(photoCount: photoCount, videoCount: videoCount, mediaCount: items.count)
    }
}
