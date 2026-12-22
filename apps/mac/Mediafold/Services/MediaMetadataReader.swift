import AVFoundation
import Foundation
import ImageIO

/// Reads the dates a media file carries: filesystem dates plus, where available,
/// EXIF dates or the video container's creation date.
enum MediaMetadataReader {
    static func readDateEvidence(url: URL, isVideo: Bool) async throws -> [FileDateEvidence] {
        let values = try url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
        var evidence: [FileDateEvidence] = []
        if let date = values.creationDate {
            evidence.append(FileDateEvidence(source: .filesystemCreation, date: date))
        }
        if let date = values.contentModificationDate {
            evidence.append(FileDateEvidence(source: .filesystemModification, date: date))
        }

        if isVideo {
            evidence.append(contentsOf: await readVideoDateEvidence(url: url))
            try Task.checkCancellation()
        } else {
            evidence.append(contentsOf: readImageDateEvidence(url: url))
        }
        return evidence
    }

    private static func readVideoDateEvidence(url: URL) async -> [FileDateEvidence] {
        let asset = AVURLAsset(url: url)
        guard let metadata = try? await asset.load(.commonMetadata) else { return [] }
        var dates: [Date] = []
        for item in metadata where item.commonKey == .commonKeyCreationDate {
            if let date = try? await item.load(.dateValue) {
                dates.append(date)
                continue
            }
            if let string = try? await item.load(.stringValue),
               let date = parseDateString(string) {
                dates.append(date)
            }
        }
        return dates
            .reduce(into: [Date]()) { uniqueDates, date in
                guard !uniqueDates.contains(where: {
                    abs($0.timeIntervalSince(date)) <= FileDateRepairPlanner.timestampTolerance
                }) else {
                    return
                }
                uniqueDates.append(date)
            }
            .map { FileDateEvidence(source: .containerCreation, date: $0) }
    }

    private static func readImageDateEvidence(url: URL) -> [FileDateEvidence] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return []
        }

        // Only the primary image is used. Auxiliary HEIC/JPEG frames often keep stale
        // timestamps through ImageIO rewrites and would falsely fail verification.
        // Each field is read with its own EXIF offset so photos from other time zones
        // are not shifted by the difference to the Mac's current zone.
        return ExifDateCodec.Field.all.compactMap { field in
            ExifDateCodec.date(for: field, in: properties).map {
                FileDateEvidence(source: field.source, date: $0)
            }
        }
    }

    private static let isoStyle = Date.ISO8601FormatStyle()
    private static let fractionalISOStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    private static func parseDateString(_ value: String) -> Date? {
        // ISO 8601 first: it carries its own offset, which a plain EXIF parse would drop.
        if let date = try? isoStyle.parse(value) { return date }
        if let date = try? fractionalISOStyle.parse(value) { return date }
        return ExifDateCodec.date(from: value)
    }
}
