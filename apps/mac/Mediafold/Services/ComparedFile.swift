import AppKit
import AVFoundation
import ImageIO
import QuickLookThumbnailing

/// What tells two pictures or videos apart at a glance, besides how they look.
struct ComparedFileDetails: Sendable, Equatable {
    var width: Int?
    var height: Int?
    /// Seconds, for a video.
    var duration: Double?
    /// The date the picture or video carries; the oldest Finder date when it carries none.
    var date: Date?
    var byteCount: Int64?

    @concurrent
    static func read(_ url: URL) async -> ComparedFileDetails {
        let isVideo = MediaFileClassifier.isVideo(url.lastPathComponent)
        var details = ComparedFileDetails()
        details.byteCount = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init)
        let evidence = (try? await MediaMetadataReader.readDateEvidence(url: url, isVideo: isVideo)) ?? []
        let isFinderDate = { (item: FileDateEvidence) in
            item.source == .filesystemCreation || item.source == .filesystemModification
        }
        details.date = evidence.first { !isFinderDate($0) }?.date ?? evidence.map(\.date).min()
        if isVideo {
            await details.readVideo(url)
        } else {
            details.readImage(url)
        }
        return details
    }

    private mutating func readImage(_ url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return }
        // Orientations 5 to 8 are turned by 90°, so the picture is shown with its sides swapped.
        let isTurned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        (self.width, self.height) = isTurned ? (height, width) : (width, height)
    }

    private mutating func readVideo(_ url: URL) async {
        let asset = AVURLAsset(url: url)
        if let duration = try? await asset.load(.duration), duration.isNumeric { self.duration = duration.seconds }
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let (size, transform) = try? await track.load(.naturalSize, .preferredTransform) else { return }
        let shown = CGRect(origin: .zero, size: size).applying(transform)
        (width, height) = (Int(shown.width.rounded()), Int(shown.height.rounded()))
    }
}

enum ComparedFilePreview {
    /// The picture, or a video's first good frame, as Quick Look draws it; nil when it can't.
    @MainActor
    static func image(of url: URL, size: CGSize, scale: CGFloat) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: size, scale: scale, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
    }

    /// The picture with its own pixels, turned upright, for looking at details. nil for a video.
    @concurrent
    static func fullSize(of url: URL) async -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            // Enough for a 48 megapixel picture; a larger panorama is scaled down to it.
            kCGImageSourceThumbnailMaxPixelSize: 8_064
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: CGSize(width: image.width, height: image.height))
    }
}
